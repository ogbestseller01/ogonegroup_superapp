<?php

namespace App\Http\Controllers\Api;

use App\Models\Technician;
use App\Models\TechnicianLocationChangeRequest as ChangeRequest;
use App\Services\GeocodingService;
use App\Services\LocationChangeNotificationService;
use App\Traits\Auditable;
use Illuminate\Database\QueryException;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;

class TechnicianLocationChangeController extends BaseApiController
{
    use Auditable;

    private const MESSAGES = [
        'en' => [
            'pending' => 'You already have a location change waiting for approval.',
            'blocked' => 'This location was rejected before and cannot be set on your account.',
            'same'    => 'This is already your current location.',
            'geocode' => 'We could not find that area. Please pick it on the map.',
            'outside' => 'Please choose a location inside Tanzania.',
            'sent'    => 'Location change sent. It will update after admin approval.',
        ],
        'sw' => [
            'pending' => 'Tayari una ombi la kubadili eneo linalosubiri idhini.',
            'blocked' => 'Eneo hili lilikataliwa awali na haliwezi kuwekwa kwenye akaunti yako.',
            'same'    => 'Hili tayari ni eneo lako la sasa.',
            'geocode' => 'Hatukuweza kupata eneo hilo. Tafadhali lichague kwenye ramani.',
            'outside' => 'Tafadhali chagua eneo lililopo ndani ya Tanzania.',
            'sent'    => 'Ombi limetumwa. Eneo litabadilika baada ya msimamizi kuidhinisha.',
        ],
    ];

    // ───────────── FUNDI ─────────────

    /** GET: current approved location + latest request. */
    public function options(Request $request)
    {
        $technician = $request->user()->technician;

        if (!$technician) {
            return $this->notFound('Technician profile not found.');
        }

        $latest = ChangeRequest::where('technician_id', $technician->id)
            ->latest('id')
            ->first();

        return $this->successResponse([
            'current'        => $this->currentLocation($technician),
            'latest_request' => $latest?->only([
                'id', 'status', 'new_area', 'new_latitude', 'new_longitude',
                'reason', 'rejection_reason', 'created_at', 'reviewed_at',
            ]),
        ]);
    }

    /** POST: creates a PENDING request. Never changes the profile. */
    public function store(Request $request, GeocodingService $geocoder)
    {
        $technician = $request->user()->technician;

        if (!$technician) {
            return $this->notFound('Technician profile not found.');
        }

        $request->merge([
            'area'   => trim((string) $request->input('area')),
            'reason' => trim((string) $request->input('reason')),
        ]);

        $data = $request->validate([
            'area'      => 'required|string|max:255',
            'latitude'  => 'nullable|required_with:longitude|numeric|between:-90,90',
            'longitude' => 'nullable|required_with:latitude|numeric|between:-180,180',
            'reason'    => 'required|string|min:10|max:1000',
        ]);

        if (isset($data['latitude'], $data['longitude'])) {
            $lat = (float) $data['latitude'];
            $lng = (float) $data['longitude'];
        } else {
            $coords = $geocoder->geocode($data['area']);
            if (!$coords) {
                return $this->errorResponse($this->msg($request, 'geocode'), 422);
            }
            $lat = (float) $coords['lat'];
            $lng = (float) $coords['lng'];
        }

        // Stops emulator or foreign GPS points.
        if (!ChangeRequest::insideTanzania($lat, $lng)) {
            return $this->errorResponse($this->msg($request, 'outside'), 422);
        }

        try {
            $result = DB::transaction(function () use ($technician, $data, $lat, $lng) {
                // Locking the Fundi row makes two quick submits run one by one.
                $locked = Technician::whereKey($technician->id)->lockForUpdate()->firstOrFail();

                $hasPending = ChangeRequest::where('technician_id', $locked->id)
                    ->where('status', ChangeRequest::PENDING)
                    ->exists();

                if ($hasPending) {
                    return 'pending';
                }
                if ($this->isSameAsCurrent($locked, $data['area'], $lat, $lng)) {
                    return 'same';
                }
                if (ChangeRequest::isBlocked($locked->id, $lat, $lng)) {
                    return 'blocked';
                }

                return ChangeRequest::create([
                    'technician_id' => $locked->id,
                    'old_area'      => $locked->area,
                    'old_latitude'  => $locked->latitude,
                    'old_longitude' => $locked->longitude,
                    'new_area'      => $data['area'],
                    'new_latitude'  => $lat,
                    'new_longitude' => $lng,
                    'reason'        => $data['reason'],
                    'status'        => ChangeRequest::PENDING,
                ]);
            }, 3);
        } catch (QueryException $e) {
            if (str_contains($e->getMessage(), 'tlcr_one_pending')) {
                return $this->errorResponse($this->msg($request, 'pending'), 409);
            }
            throw $e;
        }

        if (is_string($result)) {
            return $this->errorResponse($this->msg($request, $result), $result === 'pending' ? 409 : 422);
        }

        $this->audit('request_location_change', $result->id, "Location change requested by technician #{$technician->id}");

        // Emails the admins after the response is sent.
        LocationChangeNotificationService::dispatchSubmitted($result->id);

        return $this->created($result, $this->msg($request, 'sent'));
    }

    // ───────────── ADMIN ─────────────

    public function adminIndex(Request $request)
    {
        $filters = $request->validate([
            'status'   => 'nullable|in:pending,approved,rejected',
            'per_page' => 'nullable|integer|min:1|max:100',
        ]);

        $query = ChangeRequest::with(['technician.user', 'reviewer:id,name'])->latest('id');

        if (!empty($filters['status'])) {
            $query->where('status', $filters['status']);
        }

        return $this->successResponse($query->paginate((int) ($filters['per_page'] ?? 15)));
    }

    public function adminShow($id)
    {
        $change = ChangeRequest::with(['technician.user', 'reviewer:id,name'])->find($id);

        if (!$change) {
            return $this->notFound('Location change request not found.');
        }

        return $this->successResponse([
            'request'     => $change,
            'old_map_url' => ChangeRequest::mapUrl($change->old_latitude, $change->old_longitude),
            'new_map_url' => ChangeRequest::mapUrl($change->new_latitude, $change->new_longitude),
            'distance_km' => $change->old_latitude === null || $change->old_longitude === null
                ? null
                : round(ChangeRequest::distanceMeters(
                    $change->old_latitude, $change->old_longitude,
                    $change->new_latitude, $change->new_longitude
                ) / 1000, 2),
        ]);
    }

    /** The ONLY place a location change reaches the profile. */
    public function approve(Request $request, $id)
    {
        $result = DB::transaction(function () use ($request, $id) {
            $change = ChangeRequest::whereKey($id)->lockForUpdate()->first();

            if (!$change) {
                return ['Location change request not found.', 404];
            }
            if (!$change->isPending()) {
                return ['This request was already reviewed.', 409];
            }

            $technician = Technician::whereKey($change->technician_id)->lockForUpdate()->first();

            if (!$technician) {
                return ['This Fundi account no longer exists.', 409];
            }
            if (ChangeRequest::isBlocked($technician->id, $change->new_latitude, $change->new_longitude)) {
                return ['This location is blocked for this Fundi. Unblock it first.', 422];
            }

            $technician->forceFill([
                'area'                => $change->new_area,
                'latitude'            => $change->new_latitude,
                'longitude'           => $change->new_longitude,
                'location_updated_at' => now(),
            ])->save();

            $change->update([
                'status'      => ChangeRequest::APPROVED,
                'reviewed_by' => $request->user()->id,
                'reviewed_at' => now(),
            ]);

            return $change;
        }, 3);

        if (is_array($result)) {
            return $this->errorResponse($result[0], $result[1]);
        }

        $this->audit('approve_location_change', $result->id, "Location change #{$result->id} approved");
        LocationChangeNotificationService::dispatchDecision($result->id);

        return $this->successResponse($result->load('technician.user'), 'Location change approved.');
    }

    /** Profile stays as it is; the rejected place becomes blocked. */
    public function reject(Request $request, $id)
    {
        $data = $request->validate([
            'rejection_reason' => 'required|string|min:5|max:1000',
        ]);

        $result = DB::transaction(function () use ($request, $id, $data) {
            $change = ChangeRequest::whereKey($id)->lockForUpdate()->first();

            if (!$change) {
                return ['Location change request not found.', 404];
            }
            if (!$change->isPending()) {
                return ['This request was already reviewed.', 409];
            }

            $change->update([
                'status'           => ChangeRequest::REJECTED,
                'rejection_reason' => $data['rejection_reason'],
                'reviewed_by'      => $request->user()->id,
                'reviewed_at'      => now(),
            ]);

            return $change;
        }, 3);

        if (is_array($result)) {
            return $this->errorResponse($result[0], $result[1]);
        }

        $this->audit('reject_location_change', $result->id, "Location change #{$result->id} rejected");
        LocationChangeNotificationService::dispatchDecision($result->id);

        return $this->successResponse($result, 'Location change rejected.');
    }

    /** For a mistaken rejection. History is kept. */
    public function unblock(Request $request, $id)
    {
        $change = ChangeRequest::find($id);

        if (!$change) {
            return $this->notFound('Location change request not found.');
        }
        if ($change->status !== ChangeRequest::REJECTED || $change->unblocked_at) {
            return $this->errorResponse('There is no active block on this request.', 409);
        }

        $change->update([
            'unblocked_by' => $request->user()->id,
            'unblocked_at' => now(),
        ]);

        $this->audit('unblock_location', $change->id, "Location block #{$change->id} removed");

        return $this->successResponse($change, 'Location unblocked.');
    }

    // ───────────── HELPERS ─────────────

    private function currentLocation(Technician $t): array
    {
        return [
            'area'      => $t->area,
            'latitude'  => $t->latitude === null ? null : (float) $t->latitude,
            'longitude' => $t->longitude === null ? null : (float) $t->longitude,
        ];
    }

    private function isSameAsCurrent(Technician $t, string $area, float $lat, float $lng): bool
    {
        if ($t->latitude === null || $t->longitude === null) {
            return false;
        }

        return mb_strtolower(trim((string) $t->area)) === mb_strtolower($area)
            && ChangeRequest::distanceMeters((float) $t->latitude, (float) $t->longitude, $lat, $lng) < 50;
    }

    private function msg(Request $request, string $key): string
    {
        $lang = str_starts_with(strtolower((string) $request->header('Accept-Language')), 'sw') ? 'sw' : 'en';

        return self::MESSAGES[$lang][$key];
    }

    private function audit(string $action, int $id, string $description): void
    {
        try {
            $this->logAudit($action, 'technician_location_change', $id, $description);
        } catch (\Throwable $e) {
            Log::warning('Location change audit failed', ['error' => $e->getMessage()]);
        }
    }
}
