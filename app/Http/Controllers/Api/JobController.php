<?php

namespace App\Http\Controllers\Api;

use App\Models\Job;
use App\Models\RequestLog;
use App\Models\ServiceRequest;
use App\Models\Ticket;
use App\Services\JobNotificationService;
use App\Services\RequestNotificationService;
use App\Traits\Auditable;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Validation\ValidationException;

class JobController extends BaseApiController
{
    use Auditable;

    // Full relations are loaded, so technician.id and request.service.id
    // are always present (needed by the app's "Request this fundi again").
    private const WITH = [
        'request.service',
        'request.category',
        'technician.user',
        'customer',
        'tickets',
        'review',
    ];

    public function __construct(protected JobNotificationService $notifier)
    {
    }

    // ============================================================
    // LIST  →  GET /api/v4/admin/jobs
    // ============================================================
    public function index(Request $request)
    {
        $user  = $request->user();
        $query = Job::with(self::WITH);

        // Role scoping
        if ($user->hasRole('CUSTOMER')) {
            $query->where('customer_id', $user->id);
        } elseif ($user->hasRole('FUNDI') && $user->technician) {
            $query->where('technician_id', $user->technician->id);
        } elseif (!$user->hasRole(['ADMIN', 'MANAGER', 'SUPER_ADMIN']) && !$user->can('jobs.view')) {
            return $this->forbidden('You are not allowed to view jobs.');
        }

        // Filters
        if ($request->filled('status') && in_array($request->status, Job::STATUSES, true)) {
            $query->where('status', $request->status);
        }
        if ($request->filled('search')) {
            $s = trim((string) $request->search);
            $query->where(function ($q) use ($s) {
                $q->where('job_number', 'like', "%{$s}%")
                  ->orWhereHas('customer', fn ($c) => $c->where('name', 'like', "%{$s}%"))
                  ->orWhereHas('technician.user', fn ($u) => $u->where('name', 'like', "%{$s}%"))
                  ->orWhereHas('request', fn ($r) => $r->where('description', 'like', "%{$s}%"));
            });
        }
        if ($request->filled('from')) {
            $query->whereDate('created_at', '>=', $request->from);
        }
        if ($request->filled('to')) {
            $query->whereDate('created_at', '<=', $request->to);
        }

        // Sorting
        $sortable = ['created_at', 'completed_at', 'status', 'job_number'];
        $sort     = in_array($request->input('sort'), $sortable, true) ? $request->input('sort') : 'created_at';
        $order    = $request->input('order') === 'asc' ? 'asc' : 'desc';
        $query->orderBy($sort, $order);

        // Pagination
        $limit = max(1, min((int) $request->input('limit', 50), 200));
        $jobs = $query->paginate($limit);

        return $this->successResponse(
            $jobs->getCollection()->map(fn (Job $j) => $this->format($j))->values(),
            'Jobs retrieved successfully',
            200,
            [
                'current_page' => $jobs->currentPage(),
                'per_page'     => $jobs->perPage(),
                'total'        => $jobs->total(),
                'last_page'    => $jobs->lastPage(),
            ]
        );
    }

    // ============================================================
    // STATS  →  GET /api/v4/admin/jobs/stats
    // ============================================================
    public function stats(Request $request)
    {
        $user = $request->user();
        $base = Job::query();

        if ($user->hasRole('CUSTOMER')) {
            $base->where('customer_id', $user->id);
        } elseif ($user->hasRole('FUNDI') && $user->technician) {
            $base->where('technician_id', $user->technician->id);
        }

        $counts = (clone $base)->selectRaw('status, COUNT(*) as total')->groupBy('status')->pluck('total', 'status')->toArray();

        return $this->successResponse([
            'pending'     => (int) ($counts[Job::STATUS_PENDING]     ?? 0),
            'on_progress' => (int) ($counts[Job::STATUS_ON_PROGRESS] ?? 0),
            'completed'   => (int) ($counts[Job::STATUS_COMPLETED]   ?? 0),
            'total'       => array_sum($counts),
        ], 'Job stats retrieved');
    }

    // ============================================================
    // HISTOGRAM  →  GET /api/v4/admin/jobs/histogram (Line Chart)
    // ============================================================
    public function histogram(Request $request)
    {
        $user = $request->user();
        $base = Job::query();

        if ($user->hasRole('CUSTOMER')) {
            $base->where('customer_id', $user->id);
        } elseif ($user->hasRole('FUNDI') && $user->technician) {
            $base->where('technician_id', $user->technician->id);
        }

        // Apply Date Filters
        if ($request->filled('from')) {
            $base->whereDate('created_at', '>=', $request->from);
        }
        if ($request->filled('to')) {
            $base->whereDate('created_at', '<=', $request->to);
        }

        $period = $request->input('period', 'month');
        $data = [];

        if ($period === 'year') {
            $jobs = (clone $base)->selectRaw('YEAR(created_at) as year, COUNT(*) as count')->groupBy('year')->orderBy('year', 'asc')->get();
            foreach ($jobs as $j) { $data[] = ['name' => (string) $j->year, 'count' => $j->count]; }
        } elseif ($period === 'month') {
            $jobs = (clone $base)->selectRaw('DAY(created_at) as day, COUNT(*) as count')->whereMonth('created_at', now()->month)->whereYear('created_at', now()->year)->groupBy('day')->orderBy('day', 'asc')->get();
            foreach ($jobs as $j) { $data[] = ['name' => (string) $j->day, 'count' => $j->count]; }
        } else {
            $jobs = (clone $base)->selectRaw('DAYNAME(created_at) as day_name, DAYOFWEEK(created_at) as day_num, COUNT(*) as count')->whereBetween('created_at', [now()->startOfWeek(), now()->endOfWeek()])->groupBy('day_name', 'day_num')->orderBy('day_num', 'asc')->get();
            foreach ($jobs as $j) { $data[] = ['name' => substr($j->day_name, 0, 3), 'count' => $j->count]; }
        }

        return $this->successResponse($data, 'Histogram retrieved successfully');
    }

    // ============================================================
    // CHART DATA  →  GET /api/v4/admin/jobs/chart-data (Bar Chart)
    // ============================================================
    public function chartData(Request $request)
    {
        $user = $request->user();
        $base = Job::query();

        if ($user->hasRole('CUSTOMER')) {
            $base->where('customer_id', $user->id);
        } elseif ($user->hasRole('FUNDI') && $user->technician) {
            $base->where('technician_id', $user->technician->id);
        }

        // Apply Date Filters
        if ($request->filled('from')) {
            $base->whereDate('created_at', '>=', $request->from);
        }
        if ($request->filled('to')) {
            $base->whereDate('created_at', '<=', $request->to);
        }

        $counts = (clone $base)->selectRaw('status, COUNT(*) as count')->groupBy('status')->pluck('count', 'status')->toArray();

        $data = [
            ['name' => 'Pending', 'count' => (int) ($counts[Job::STATUS_PENDING] ?? 0)],
            ['name' => 'On Progress', 'count' => (int) ($counts[Job::STATUS_ON_PROGRESS] ?? 0)],
            ['name' => 'Completed', 'count' => (int) ($counts[Job::STATUS_COMPLETED] ?? 0)],
        ];

        return $this->successResponse($data, 'Chart data retrieved successfully');
    }

    // ============================================================
    // SHOW  →  GET /api/v4/admin/jobs/{id}
    // ============================================================
    public function show(Request $request, $id)
    {
        $job = $this->findForUser($request, $id);
        return $job ? $this->successResponse($this->format($job)) : $this->notFound('Job not found.');
    }

    // ============================================================
    // MARK COMPLETE  →  POST /api/v4/jobs/{id}/complete
    // No OTP / SMS. The caller must confirm by sending the job number.
    // ============================================================
    public function complete(Request $request, $id)
    {
        try {
            $data = $request->validate(['job_number' => 'required|string|max:64']);
        } catch (ValidationException $e) {
            return $this->validationError($e->errors());
        }

        $user = $request->user();
        $job  = $this->findForUser($request, $id, customerOnly: false, allowAdmin: true);

        if (!$job) return $this->notFound('Job not found.');
        if ($job->isCompleted()) return $this->errorResponse('This job is already completed.', 422);
        if (!$job->canComplete()) return $this->errorResponse('This job can no longer be completed.', 422);

        // The typed job number must match this job.
        if (!hash_equals(strtoupper(trim($job->job_number)), strtoupper(trim($data['job_number'])))) {
            return $this->errorResponse('The job number does not match. Please check it and try again.', 422);
        }

        try {
            DB::transaction(function () use ($job, $request, $user) {
                // Lock the row so a double tap cannot complete (and count) the job twice.
                $locked = Job::whereKey($job->id)->lockForUpdate()->first();

                if (!$locked || !$locked->canComplete()) {
                    throw new \DomainException('already_completed');
                }

                $locked->forceFill([
                    'status'       => Job::STATUS_COMPLETED,
                    'completed_at' => now(),
                ])->save();

                $locked->technician?->increment('completed_jobs_count');
                $sr = $locked->request;
                $this->logRequestAction($locked->request_id, $user->id, 'job_completed', $sr?->status, $sr?->status ?? ServiceRequest::STATUS_ACCEPTED, "Job {$locked->job_number} completed", $request->ip());
            });
        } catch (\DomainException $e) {
            return $this->errorResponse('This job is already completed.', 422);
        } catch (\Throwable $e) {
            Log::error('Job completion failed: ' . $e->getMessage(), ['job_id' => $job->id]);
            return $this->errorResponse('Failed to complete the job.', 500);
        }

        $job->refresh();
        $job->load(self::WITH);

        try { $this->notifier->jobCompleted($job); } catch (\Throwable $e) {}
        $this->logAudit('complete_job', 'job', $job->id, "Job {$job->job_number} completed");

        return $this->successResponse($this->format($job), 'Job completed.');
    }

    // ============================================================
    // REBOOK  →  POST /api/v4/jobs/{id}/rebook
    // Same fundi + same service as the old job. Skips the "nearby / verified /
    // offers service" discovery checks: the customer already worked with them.
    // Creates request (accepted) + job (on-progress) + ticket (on-progress).
    // ============================================================
    public function rebook(Request $request, $id)
    {
        try {
            $data = $request->validate([
                'description' => 'required|string|min:5|max:1000',
                'latitude'    => 'nullable|numeric|between:-90,90',
                'longitude'   => 'nullable|numeric|between:-180,180',
            ]);
        } catch (ValidationException $e) {
            return $this->validationError($e->errors());
        }

        $user = $request->user();
        if (!$user || !$user->hasRole('CUSTOMER')) {
            return $this->forbidden('Only customers can request a fundi again.');
        }

        $old = Job::with(['request', 'technician.user'])->find($id);
        if (!$old || (int) $old->customer_id !== (int) $user->id) {
            return $this->notFound('Job not found.');
        }

        $oldRequest = $old->request;
        $tech       = $old->technician;
        $serviceId  = $oldRequest?->service_id;

        // Only hard stop: the fundi account or the service link is gone.
        if (!$tech || !$tech->user || !$serviceId) {
            return $this->errorResponse(
                'This job is missing its fundi or service, so it cannot be requested again.',
                422
            );
        }
        if ((int) $tech->user_id === (int) $user->id) {
            return $this->errorResponse('You cannot send a request to yourself.', 422);
        }

        // Stop double taps / duplicates: one open job per fundi + service.
        $open = Job::where('customer_id', $user->id)
            ->where('technician_id', $tech->id)
            ->whereIn('status', [Job::STATUS_PENDING, Job::STATUS_ON_PROGRESS])
            ->whereHas('request', fn ($q) => $q->where('service_id', $serviceId))
            ->first();

        if ($open) {
            return $this->errorResponse(
                "You already have an open job ({$open->job_number}) with this fundi for this service.",
                422
            );
        }

        try {
            [$newRequest, $newJob] = DB::transaction(function () use ($user, $tech, $serviceId, $oldRequest, $data) {
                $sr = ServiceRequest::create([
                    'customer_id'   => $user->id,
                    'technician_id' => $tech->id,
                    'service_id'    => $serviceId,
                    'category_id'   => $oldRequest->category_id,
                    'description'   => $data['description'],
                    'latitude'      => $data['latitude']  ?? $oldRequest->latitude,
                    'longitude'     => $data['longitude'] ?? $oldRequest->longitude,
                    'status'        => ServiceRequest::STATUS_ACCEPTED,
                ]);

                $job = Job::create([
                    'request_id'    => $sr->id,
                    'technician_id' => $tech->id,
                    'customer_id'   => $user->id,
                    'status'        => Job::STATUS_ON_PROGRESS,
                    'started_at'    => now(),
                ]);

                Ticket::create([
                    'job_id'      => $job->id,
                    'status'      => Ticket::STATUS_ON_PROGRESS,
                    'title'       => ($sr->service->name ?? 'Service') . ' — ' . $job->job_number,
                    'description' => $sr->description,
                ]);

                return [$sr, $job];
            });
        } catch (\Throwable $e) {
            Log::error('Job rebook failed: ' . $e->getMessage(), ['job_id' => $old->id]);
            return $this->errorResponse('Failed to request this fundi again. Please try again.', 500);
        }

        $ip = $request->ip();
        $this->logRequestAction($newRequest->id, $user->id, 'rebooked', null, ServiceRequest::STATUS_ACCEPTED,
            "Rebooked from job {$old->job_number}", $ip);
        $this->logRequestAction($newRequest->id, $user->id, 'job_created', ServiceRequest::STATUS_ACCEPTED,
            ServiceRequest::STATUS_ACCEPTED, "Job {$newJob->job_number} created from rebook", $ip);

        // Tell the fundi after the response is sent (never blocks the customer).
        $newRequest->load(['customer', 'technician.user', 'service', 'category']);
        app()->terminating(function () use ($newRequest) {
            try {
                app(RequestNotificationService::class)->notifyFundiNewRequest($newRequest);
            } catch (\Throwable $e) {
                Log::error('Rebook notify failed: ' . $e->getMessage());
            }
        });

        $this->logAudit('rebook_job', 'job', $newJob->id, "Rebooked from job {$old->job_number}");

        $newJob->load(self::WITH);

        return $this->successResponse($this->format($newJob), 'New job created with this fundi.', 201);
    }

    // ============================================================
    // HELPERS
    // ============================================================
    private function findForUser(Request $request, $id, bool $customerOnly = false, bool $allowAdmin = false): ?Job
    {
        $user = $request->user();
        $job  = Job::with(self::WITH)->find($id);
        if (!$job || !$user) return null;

        $isCustomer = (int) $job->customer_id === (int) $user->id;
        $isFundi    = $user->hasRole('FUNDI') && $user->technician && (int) $user->technician->id === (int) $job->technician_id;
        $isAdmin    = $user->hasRole(['ADMIN', 'MANAGER', 'SUPER_ADMIN']) || $user->can('jobs.view');

        if ($customerOnly) return ($isCustomer || ($allowAdmin && $isAdmin)) ? $job : null;
        return ($isCustomer || $isFundi || $isAdmin) ? $job : null;
    }

    private function logRequestAction(int $requestId, int $userId, string $action, ?string $old, string $new, ?string $notes, ?string $ip): void
    {
        try {
            RequestLog::create(['request_id' => $requestId, 'user_id' => $userId, 'action' => $action, 'old_status' => $old, 'new_status' => $new, 'notes' => $notes, 'ip_address' => $ip]);
        } catch (\Throwable $e) {}
    }

    private function format(Job $job): array
    {
        $tech   = $job->technician;
        $sr     = $job->request;
        $ticket = $job->tickets->sortByDesc('id')->first();

        return [
            'id'            => $job->id,
            'job_number'    => $job->job_number,
            'status'        => $job->status,
            'started_at'    => $job->started_at,
            'completed_at'  => $job->completed_at,
            'notes'         => $job->notes,
            'created_at'    => $job->created_at,

            // Flat ids for "Request this fundi again" (fallback if nested objects are missing).
            'technician_id' => $job->technician_id,
            'service_id'    => $sr?->service_id,

            'request'       => $sr ? [
                'id'          => $sr->id,
                'service_id'  => $sr->service_id,
                'description' => $sr->description,
                'service'     => $sr->service ? ['id' => $sr->service->id, 'name' => $sr->service->name] : null,
                'category'    => $sr->category ? ['id' => $sr->category->service_categoryID, 'name' => $sr->category->category_name] : null,
            ] : null,
            'technician'    => $tech ? [
                'id'            => $tech->id,
                'user_id'       => $tech->user_id,
                'name'          => $tech->user->name ?? null,
                'phone'         => $tech->user->phone ?? null,
                'email'         => $tech->user->email ?? null,
                'profile_photo' => $tech->profile_photo ? url('storage/' . ltrim($tech->profile_photo, '/')) : null,
                'area'          => $tech->area,
                'rating'        => (float) ($tech->rating ?? 0),
            ] : null,
            'customer'      => $job->customer ? ['id' => $job->customer->id, 'name' => $job->customer->name] : null,
            'ticket'        => $ticket ? [
                'id'            => $ticket->id,
                'ticket_number' => $ticket->ticket_number,
                'status'        => $ticket->status,
                'title'         => $ticket->title,
                'description'   => $ticket->description,
                'completed_at'  => $ticket->completed_at,
            ] : null,
            'review'        => $job->review ? [
                'id'         => $job->review->id,
                'rating'     => (float) $job->review->rating,
                'comment'    => $job->review->comment,
                'created_at' => $job->review->created_at?->toIso8601String(),
            ] : null,
        ];
    }
}