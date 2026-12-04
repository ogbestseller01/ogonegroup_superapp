<?php

namespace App\Http\Controllers\Api;

use App\Models\Service;
use App\Models\Technician;
use App\Models\TechnicianBlockedService;
use App\Models\TechnicianLocationChangeRequest as LocationChange;
use App\Models\TechnicianPaymentAccount;
use App\Models\TechnicianServiceChangeRequest as ServiceChange;
use App\Traits\Auditable;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;

/**
 * GET /v20/admin/technicians/{id}/overview
 *
 * One call for the admin Technician Details screen:
 * technician + user + services + portfolios + subscriptions,
 * payout account (masked unless the admin has technicians.payment-account.view),
 * and the latest service / location change requests (only if the admin
 * has service-changes.view / location-changes.view).
 *
 * Heavy biometric images stay in /biometrics.
 */
class AdminTechnicianProfileController extends BaseApiController
{
    use Auditable;

    public function overview(Request $request, $id)
    {
        $this->checkPermission('technicians.view');

        $admin = $request->user();

        $technician = Technician::with([
            'user.subscriptions.rateCard',
            'services.categories',
            'portfolios',
            'paymentAccount',
        ])->find($id);

        if (!$technician) {
            return $this->notFound('Technician not found.');
        }

        $canReveal = $admin->can('technicians.payment-account.view');
        $payment   = $this->presentPayment($technician->paymentAccount, $canReveal);

        if ($payment && $canReveal) {
            try {
                // The number itself is never logged.
                $this->logAudit(
                    'view_payment_account',
                    'technician',
                    $technician->id,
                    'Payout account viewed by admin'
                );
            } catch (\Throwable $e) {
                Log::warning('Payment account view audit failed', ['error' => $e->getMessage()]);
            }
        }

        // Keep the raw (decrypted) account out of the technician payload.
        $technician->unsetRelation('paymentAccount');
        $technician->makeVisible(['nida', 'id_document_image']);

        $blockedIds = TechnicianBlockedService::idsFor($technician->id);

        return $this->successResponse([
            'technician'       => $technician,
            'payment_account'  => $payment,
            'location_changes' => $admin->can('location-changes.view')
                ? $this->locationChanges($technician->id)
                : null,
            'service_changes'  => $admin->can('service-changes.view')
                ? $this->serviceChanges($technician->id)
                : null,
            'blocked_services' => $admin->can('service-changes.view')
                ? Service::whereIn('id', $blockedIds)->get(['id', 'name', 'swahili_name'])
                : [],
        ]);
    }

    // ───────────── helpers ─────────────

    private function presentPayment(?TechnicianPaymentAccount $a, bool $reveal): ?array
    {
        if (!$a) {
            return null;
        }

        $number = (string) $a->account_number;

        return [
            'account_type'   => $a->account_type,
            'provider_name'  => $a->provider_name,
            'account_name'   => $a->account_name,
            'account_number' => $reveal ? $number : $this->mask($number),
            'masked'         => !$reveal,
            'updated_at'     => $a->updated_at?->toIso8601String(),
        ];
    }

    private function mask(string $number): string
    {
        $len = mb_strlen($number);

        if ($len <= 4) {
            return str_repeat('•', $len);
        }

        return str_repeat('•', $len - 4) . mb_substr($number, -4);
    }

    private function locationChanges(int $technicianId): array
    {
        return LocationChange::with('reviewer:id,name')
            ->where('technician_id', $technicianId)
            ->latest('id')
            ->limit(10)
            ->get()
            ->map(function (LocationChange $c) {
                $hasOld = $c->old_latitude !== null && $c->old_longitude !== null;

                return [
                    'id'               => $c->id,
                    'status'           => $c->status,
                    'reason'           => $c->reason,
                    'rejection_reason' => $c->rejection_reason,
                    'old_area'         => $c->old_area,
                    'old_latitude'     => $c->old_latitude,
                    'old_longitude'    => $c->old_longitude,
                    'new_area'         => $c->new_area,
                    'new_latitude'     => $c->new_latitude,
                    'new_longitude'    => $c->new_longitude,
                    'old_map_url'      => LocationChange::mapUrl($c->old_latitude, $c->old_longitude),
                    'new_map_url'      => LocationChange::mapUrl($c->new_latitude, $c->new_longitude),
                    'distance_km'      => $hasOld
                        ? round(LocationChange::distanceMeters(
                            $c->old_latitude, $c->old_longitude,
                            $c->new_latitude, $c->new_longitude
                        ) / 1000, 2)
                        : null,
                    'blocked'          => $c->status === LocationChange::REJECTED && !$c->unblocked_at,
                    'created_at'       => $c->created_at?->toIso8601String(),
                    'reviewed_at'      => $c->reviewed_at?->toIso8601String(),
                    'reviewer'         => $c->reviewer?->only(['id', 'name']),
                ];
            })
            ->values()
            ->all();
    }

    private function serviceChanges(int $technicianId): array
    {
        $rows = ServiceChange::with('reviewer:id,name')
            ->where('technician_id', $technicianId)
            ->latest('id')
            ->limit(10)
            ->get();

        $ids = $rows
            ->flatMap(fn (ServiceChange $c) => array_merge($c->added_service_ids ?? [], $c->removed_service_ids ?? []))
            ->map(fn ($v) => (int) $v)
            ->unique()
            ->values()
            ->all();

        $services = Service::whereIn('id', $ids)->get()->keyBy('id');

        $describe = fn (array $list) => collect($list)->map(fn ($sid) => [
            'id'      => (int) $sid,
            'name'    => $services->get((int) $sid)?->name,
            'name_sw' => $services->get((int) $sid)?->swahili_name,
        ])->values();

        return $rows->map(fn (ServiceChange $c) => [
            'id'               => $c->id,
            'status'           => $c->status,
            'reason'           => $c->reason,
            'rejection_reason' => $c->rejection_reason,
            'added_services'   => $describe($c->added_service_ids ?? []),
            'removed_services' => $describe($c->removed_service_ids ?? []),
            'created_at'       => $c->created_at?->toIso8601String(),
            'reviewed_at'      => $c->reviewed_at?->toIso8601String(),
            'reviewer'         => $c->reviewer?->only(['id', 'name']),
        ])->values()->all();
    }
}