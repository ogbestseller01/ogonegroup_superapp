<?php

namespace App\Http\Controllers\Api;

use App\Models\Job;
use App\Models\JobJourney;
use App\Services\JourneyNotificationService;
use App\Traits\Auditable;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Validation\ValidationException;

class JobJourneyController extends BaseApiController
{
    use Auditable;

    // GET /api/v4/jobs/{id}/journey  (fundi, customer, admin)
    public function show(Request $request, $id)
    {
        [$job] = $this->resolve($request, $id);
        if (!$job) return $this->notFound('Job not found.');

        return $this->successResponse($this->payload($job, $this->latest($job->id)));
    }

    // POST /api/v4/jobs/{id}/journey/start  (fundi)
    public function start(Request $request, $id)
    {
        [$job, $role] = $this->resolve($request, $id);
        if (!$job) return $this->notFound('Job not found.');
        if ($role !== 'fundi') return $this->forbidden('Only the assigned fundi can start the journey.');

        try {
            $data = $request->validate([
                'latitude'  => 'required|numeric|between:-90,90',
                'longitude' => 'required|numeric|between:-180,180',
            ]);
        } catch (ValidationException $e) {
            return $this->validationError($e->errors());
        }

        if (!$job->canComplete()) {
            return $this->errorResponse('This job is already finished.', 422);
        }

        $sr = $job->request;
        if (!$sr || $sr->latitude === null || $sr->longitude === null) {
            return $this->errorResponse('The customer did not share a location for this job.', 422);
        }

        $lat = (float) $data['latitude'];
        $lng = (float) $data['longitude'];

        $journey = DB::transaction(function () use ($job, $sr, $lat, $lng) {
            // Lock the job so a double tap cannot create two journeys.
            Job::whereKey($job->id)->lockForUpdate()->first();

            $existing = JobJourney::where('job_id', $job->id)
                ->where('status', JobJourney::ON_THE_WAY)->latest('id')->first();
            if ($existing) return [$existing, false];

            $new = JobJourney::create([
                'job_id'          => $job->id,
                'technician_id'   => $job->technician_id,
                'customer_id'     => $job->customer_id,
                'status'          => JobJourney::ON_THE_WAY,
                'start_latitude'  => $lat,
                'start_longitude' => $lng,
                'dest_latitude'   => $sr->latitude,
                'dest_longitude'  => $sr->longitude,
                'last_latitude'   => $lat,
                'last_longitude'  => $lng,
                'last_located_at' => now(),
                'distance_m'      => (int) round(JobJourney::distanceMeters($lat, $lng, $sr->latitude, $sr->longitude)),
                'started_at'      => now(),
            ]);

            return [$new, true];
        });

        [$journey, $created] = $journey;

        $this->saveLiveLocation($job, $lat, $lng);

        if ($created) {
            $this->audit('start_journey', $job->id, "Journey started for job {$job->job_number}");
            // Always tell the customer the journey started (push + in-app + email).
            JourneyNotificationService::dispatchStarted($journey->id);
            // If the fundi is already at the place, arrive straight away.
            $this->checkArrival($journey, $lat, $lng);
        }

        return $this->successResponse(
            $this->payload($job, $journey->fresh()),
            $created ? 'Journey started.' : 'Journey already started.'
        );
    }

    // POST /api/v4/jobs/{id}/journey/location  (fundi, every few seconds)
    public function location(Request $request, $id)
    {
        [$job, $role] = $this->resolve($request, $id);
        if (!$job) return $this->notFound('Job not found.');
        if ($role !== 'fundi') return $this->forbidden('Only the assigned fundi can send location.');

        try {
            $data = $request->validate([
                'latitude'  => 'required|numeric|between:-90,90',
                'longitude' => 'required|numeric|between:-180,180',
            ]);
        } catch (ValidationException $e) {
            return $this->validationError($e->errors());
        }

        $journey = $this->latest($job->id);
        if (!$journey) return $this->errorResponse('No journey for this job.', 422);

        // Already arrived / cancelled: just tell the app the final state.
        if (!$journey->isActive()) {
            return $this->successResponse($this->payload($job, $journey));
        }

        if (!$job->canComplete()) {
            return $this->errorResponse('This job is already finished.', 422);
        }

        $lat = (float) $data['latitude'];
        $lng = (float) $data['longitude'];

        $journey->forceFill([
            'last_latitude'   => $lat,
            'last_longitude'  => $lng,
            'last_located_at' => now(),
            'distance_m'      => (int) round(JobJourney::distanceMeters(
                $lat, $lng, $journey->dest_latitude, $journey->dest_longitude
            )),
        ])->save();

        $this->saveLiveLocation($job, $lat, $lng);
        $this->checkArrival($journey, $lat, $lng);

        return $this->successResponse($this->payload($job, $journey->fresh()));
    }

    // POST /api/v4/jobs/{id}/journey/cancel  (fundi)
    public function cancel(Request $request, $id)
    {
        [$job, $role] = $this->resolve($request, $id);
        if (!$job) return $this->notFound('Job not found.');
        if ($role !== 'fundi') return $this->forbidden('Only the assigned fundi can cancel the journey.');

        $reason = trim((string) $request->input('reason', ''));

        $journey = DB::transaction(function () use ($job, $reason) {
            $j = JobJourney::where('job_id', $job->id)
                ->where('status', JobJourney::ON_THE_WAY)
                ->lockForUpdate()->latest('id')->first();

            if (!$j) return null;

            $j->forceFill([
                'status'        => JobJourney::CANCELLED,
                'cancelled_at'  => now(),
                'cancel_reason' => $reason !== '' ? mb_substr($reason, 0, 255) : null,
            ])->save();

            return $j;
        });

        if (!$journey) {
            return $this->errorResponse('There is no active journey to cancel.', 422);
        }

        $this->audit('cancel_journey', $job->id, "Journey cancelled for job {$job->job_number}");
        JourneyNotificationService::dispatchCancelled($journey->id);

        return $this->successResponse($this->payload($job, $journey->fresh()), 'Journey cancelled.');
    }

    // ============================================================
    // HELPERS
    // ============================================================

    /** @return array{0: ?Job, 1: ?string} */
    private function resolve(Request $request, $id): array
    {
        $user = $request->user();
        $job  = Job::with(['request.service', 'customer', 'technician.user'])->find($id);

        if (!$job || !$user) return [null, null];

        $isFundi = $user->hasRole('FUNDI') && $user->technician
            && (int) $user->technician->id === (int) $job->technician_id;
        $isCustomer = (int) $job->customer_id === (int) $user->id;
        $isAdmin = $user->hasRole(['ADMIN', 'MANAGER', 'SUPER_ADMIN']) || $user->can('jobs.view');

        $role = $isFundi ? 'fundi' : ($isCustomer ? 'customer' : ($isAdmin ? 'admin' : null));

        return $role ? [$job, $role] : [null, null];
    }

    private function latest(int $jobId): ?JobJourney
    {
        return JobJourney::where('job_id', $jobId)->latest('id')->first();
    }

    /** Marks the journey arrived when inside the radius. Notifies once. */
    private function checkArrival(JobJourney $journey, float $lat, float $lng): bool
    {
        $d = JobJourney::distanceMeters($lat, $lng, $journey->dest_latitude, $journey->dest_longitude);
        if ($d > JobJourney::ARRIVAL_RADIUS_M) return false;

        $arrived = DB::transaction(function () use ($journey) {
            $locked = JobJourney::whereKey($journey->id)->lockForUpdate()->first();
            if (!$locked || !$locked->isActive()) return false;

            $locked->forceFill([
                'status'     => JobJourney::ARRIVED,
                'arrived_at' => now(),
            ])->save();

            return true;
        });

        if ($arrived) {
            $this->audit('journey_arrived', $journey->job_id, "Fundi arrived (journey #{$journey->id})");
            JourneyNotificationService::dispatchArrived($journey->id);
        }

        return $arrived;
    }

    private function saveLiveLocation(Job $job, float $lat, float $lng): void
    {
        try {
            $job->technician?->forceFill([
                'live_latitude'            => $lat,
                'live_longitude'           => $lng,
                'live_location_updated_at' => now(),
                'location_updated_at'      => now(),
            ])->save();
        } catch (\Throwable $e) {
            Log::warning('Journey live location save failed', ['error' => $e->getMessage()]);
        }
    }

    private function payload(Job $job, ?JobJourney $j): array
    {
        $sr   = $job->request;
        $dest = ($sr && $sr->latitude !== null && $sr->longitude !== null)
            ? [
                'lat'   => (float) $sr->latitude,
                'lng'   => (float) $sr->longitude,
                'place' => app(\App\Services\ReverseGeocodingService::class)->name(
                    (float) $sr->latitude,
                    (float) $sr->longitude,
                    request()->user()?->locale === 'sw' ? 'sw' : 'en'
                ),
            ]
            : null;

        return [
            'job_id'     => $job->id,
            'job_number' => $job->job_number,
            'job_status' => $job->status,
            'customer'   => $job->customer ? ['id' => $job->customer->id, 'name' => $job->customer->name] : null,
            'destination' => $dest,
            'can_start'  => $dest !== null && $job->canComplete() && (!$j || !$j->isActive()),
            'journey'    => $j ? [
                'id'              => $j->id,
                'status'          => $j->status,
                'started_at'      => $j->started_at?->toIso8601String(),
                'arrived_at'      => $j->arrived_at?->toIso8601String(),
                'cancelled_at'    => $j->cancelled_at?->toIso8601String(),
                'distance_m'      => $j->distance_m,
                'last_lat'        => $j->last_latitude,
                'last_lng'        => $j->last_longitude,
                'last_located_at' => $j->last_located_at?->toIso8601String(),
            ] : null,
        ];
    }

    private function audit(string $action, int $jobId, string $description): void
    {
        try {
            $this->logAudit($action, 'job', $jobId, $description);
        } catch (\Throwable $e) {
            Log::warning('Journey audit failed', ['error' => $e->getMessage()]);
        }
    }
}