<?php

namespace App\Http\Controllers\Api;

use App\Jobs\NotifyJobReassigned;
use App\Models\Job;
use App\Models\JobReassignment;
use App\Models\RequestLog;
use App\Models\ServiceRequest;
use App\Models\Technician;
use App\Services\JobReassignmentMailer;
use App\Traits\Auditable;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\ValidationException;

class JobReassignmentController extends BaseApiController
{
    use Auditable;

    // ─── GET technicians (dropdown) ?job_id=3&search=juma ───
    public function technicians(Request $request)
    {
        if (!$request->user()->can('jobs.reassign')) {
            return $this->forbidden('You are not allowed to reassign jobs.');
        }

        $job = $request->filled('job_id')
            ? Job::find($request->integer('job_id'))
            : null;

        $serviceId = $job
            ? ServiceRequest::withTrashed()->find($job->request_id)?->service_id
            : null;

        $query = $this->activeTechnicians()->with(['user', 'services']);

        if ($job) {
            $query->where('id', '!=', $job->technician_id)
                  ->where('user_id', '!=', $job->customer_id);
        }

        if ($request->filled('search')) {
            $s = trim((string) $request->input('search'));
            $query->where(function ($q) use ($s) {
                $q->where('area', 'like', "%{$s}%")
                  ->orWhereHas('user', fn ($u) => $u->where('name', 'like', "%{$s}%")
                      ->orWhere('phone', 'like', "%{$s}%"));
            });
        }

        $data = $query->get()->map(function (Technician $t) use ($serviceId) {
            return $this->tech($t) + [
                'label'          => trim(($t->user->name ?? 'Unknown') . ' - ' . ($t->area ?? '')),
                'rating'         => (float) ($t->rating ?? 0),
                'is_online'      => (bool) $t->is_online,
                'services'       => $t->services->pluck('name')->values(),
                'offers_service' => $serviceId ? $t->services->contains('id', $serviceId) : null,
            ];
        })->sortBy([['offers_service', 'desc'], ['name', 'asc']])->values();

        return $this->successResponse($data, 'Active technicians retrieved.');
    }

    // ─── GET all reassignments (history screen) ───
    public function index(Request $request)
    {
        if (!$this->canViewHistory($request->user())) {
            return $this->forbidden('You are not allowed to view reassignments.');
        }

        $query = JobReassignment::with([
            'job.technician.user', 'fromTechnician.user', 'toTechnician.user', 'admin',
        ]);

        if ($request->filled('search')) {
            $s = trim((string) $request->input('search'));
            $query->where(function ($q) use ($s) {
                $q->whereHas('job', fn ($j) => $j->where('job_number', 'like', "%{$s}%"))
                  ->orWhereHas('fromTechnician.user', fn ($u) => $u->where('name', 'like', "%{$s}%"))
                  ->orWhereHas('toTechnician.user', fn ($u) => $u->where('name', 'like', "%{$s}%"));
            });
        }

        $limit = max(1, min((int) $request->input('limit', 20), 100));
        $page  = $query->latest('id')->paginate($limit);

        $data = $page->getCollection()->map(function (JobReassignment $r) {
            $owner = $r->job?->technician;

            return $this->format($r) + [
                'job_number'     => $r->job?->job_number,
                'current_status' => $r->job?->status,
                'current_owner'  => $owner ? $this->tech($owner) : null,
            ];
        })->values();

        return $this->successResponse($data, 'Reassignments retrieved.', 200, [
            'current_page' => $page->currentPage(),
            'per_page'     => $page->perPage(),
            'total'        => $page->total(),
            'last_page'    => $page->lastPage(),
        ]);
    }

    // ─── POST reassign (multipart/form-data) ───
    public function reassign(Request $request, $jobId, JobReassignmentMailer $mailer)
    {
        $admin = $request->user();

        if (!$admin->can('jobs.reassign')) {
            return $this->forbidden('You are not allowed to reassign jobs.');
        }

        try {
            $data = $request->validate([
                'technician_id' => 'required|integer|exists:technicians,id',
                'description'   => 'required|string|min:5|max:2000',
                'attachments'   => 'nullable|array|max:5',
                'attachments.*' => 'file|mimes:pdf,xls,xlsx,csv,doc,docx,txt,jpg,jpeg,png|max:5120',
            ]);
        } catch (ValidationException $e) {
            return $this->validationError($e->errors());
        }

        if (!Job::whereKey($jobId)->exists()) {
            return $this->notFound('Job not found.');
        }

        $stored = [];

        try {
            foreach ($request->file('attachments', []) as $file) {
                $path = $file->store("job_reassignments/{$jobId}", 'local'); // private
                if (!$path) {
                    throw new \RuntimeException('Could not store attachment.');
                }
                $stored[] = [
                    'name' => $file->getClientOriginalName(),
                    'path' => $path,
                    'size' => $file->getSize(),
                ];
            }

            $result = DB::transaction(function () use ($jobId, $data, $admin, $stored) {
                // Lock so two admins (or a completion) cannot clash.
                $job = Job::whereKey($jobId)->lockForUpdate()->firstOrFail();

                if ($job->status !== Job::STATUS_ON_PROGRESS) {
                    return "Only an on-progress job can be reassigned. This job is {$job->status}.";
                }

                $new = $this->activeTechnicians()->find($data['technician_id']);

                if (!$new) {
                    return 'The selected technician is not active.';
                }
                if ((int) $new->id === (int) $job->technician_id) {
                    return 'This job already belongs to that technician.';
                }
                if ((int) $new->user_id === (int) $job->customer_id) {
                    return 'The customer cannot be assigned to their own job.';
                }

                $fromId = $job->technician_id;

                // Moves job + its tickets (tickets are scoped through the job).
                $job->forceFill([
                    'technician_id'             => $new->id,
                    'completion_otp'            => null,
                    'completion_otp_expires_at' => null,
                    'completion_otp_attempts'   => 0,
                ])->save();

                // Moves the request, so the old fundi no longer sees it.
                // withTrashed: some jobs point to a soft-deleted request.
                $sr = ServiceRequest::withTrashed()->find($job->request_id);
                $sr?->forceFill(['technician_id' => $new->id])->save();

                $record = JobReassignment::create([
                    'job_id'             => $job->id,
                    'request_id'         => $job->request_id,
                    'from_technician_id' => $fromId,
                    'to_technician_id'   => $new->id,
                    'reassigned_by'      => $admin->id,
                    'description'        => $data['description'],
                    'attachments'        => $stored,
                    'job_status'         => $job->status,
                ]);

                return [$record, $sr];
            });
        } catch (\Throwable $e) {
            Storage::disk('local')->delete(array_column($stored, 'path'));
            Log::error('Job reassignment failed', ['job_id' => $jobId, 'error' => $e->getMessage()]);
            return $this->errorResponse('Failed to reassign the job. Please try again.', 500);
        }

        if (is_string($result)) {
            Storage::disk('local')->delete(array_column($stored, 'path'));
            return $this->errorResponse($result, 422);
        }

        [$record, $sr] = $result;

        if ($sr) {
            $this->logReassignment($request, $sr, $record);
        }

        $this->logAudit('reassign_job', 'job', $record->job_id,
            "Job #{$record->job_id} moved from technician #{$record->from_technician_id} to #{$record->to_technician_id}");

        // In-app + push to the new technician and the customer.
        $this->dispatchNotifications($record);

        // Emails go after the response so the admin does not wait.
        app()->terminating(function () use ($mailer, $record) {
            try {
                $mailer->send($record);
            } catch (\Throwable $e) {
                Log::error('Reassignment emails failed: ' . $e->getMessage());
            }
        });

        return $this->successResponse($this->format($record), 'Job reassigned successfully.');
    }

    // ─── GET history: current owner + who moved it to whom ───
    public function history(Request $request, $jobId)
    {
        if (!$this->canViewHistory($request->user())) {
            return $this->forbidden('You are not allowed to view reassignments.');
        }

        $job = Job::with('technician.user')->find($jobId);

        if (!$job) {
            return $this->notFound('Job not found.');
        }

        $history = JobReassignment::with(['fromTechnician.user', 'toTechnician.user', 'admin'])
            ->where('job_id', $job->id)
            ->latest('id')
            ->get();

        return $this->successResponse([
            'job_id'        => $job->id,
            'job_number'    => $job->job_number,
            'status'        => $job->status,
            'can_reassign'  => $job->status === Job::STATUS_ON_PROGRESS,
            'current_owner' => $job->technician ? $this->tech($job->technician) : null,
            'history'       => $history->map(fn ($r) => $this->format($r))->values(),
        ], 'Reassignment history retrieved.');
    }

    // ─── GET attachment download (admin or current owner) ───
    public function download(Request $request, $id, $index)
    {
        $record = JobReassignment::with('job')->find($id);
        $user   = $request->user();

        $isOwner = $record?->job && $user->technician
            && (int) $user->technician->id === (int) $record->job->technician_id;

        if (!$record || (!$this->canViewHistory($user) && !$isOwner)) {
            return $this->notFound('Attachment not found.');
        }

        $file = $record->attachments[(int) $index] ?? null;

        if (!$file || !Storage::disk('local')->exists($file['path'])) {
            return $this->notFound('Attachment not found.');
        }

        return Storage::disk('local')->download($file['path'], $file['name']);
    }

    // ─── Helpers ───
    private function logReassignment(Request $request, ServiceRequest $sr, JobReassignment $record): void
    {
        try {
            RequestLog::create([
                'request_id' => $sr->id,
                'user_id'    => $request->user()->id,
                'action'     => 'reassigned',
                'old_status' => $sr->status,
                'new_status' => $sr->status,
                'notes'      => "Technician #{$record->from_technician_id} -> #{$record->to_technician_id}",
                'ip_address' => $request->ip(),
            ]);
        } catch (\Throwable $e) {
            Log::warning('Reassignment request log failed: ' . $e->getMessage());
        }
    }

    // Runs after the response; a failure never undoes the reassignment.
    private function dispatchNotifications(JobReassignment $record): void
    {
        try {
            NotifyJobReassigned::dispatch($record->id)->afterResponse();
        } catch (\Throwable $e) {
            Log::warning('Could not dispatch reassignment notifications', [
                'reassignment_id' => $record->id,
                'error'           => $e->getMessage(),
            ]);
        }
    }

    private function canViewHistory($user): bool
    {
        return $user->can('jobs.reassignments.view') || $user->can('jobs.reassign');
    }

    private function activeTechnicians()
    {
        return Technician::query()
            ->where('verified', true)
            ->where('verification_status', 'approved')
            ->whereHas('user', fn ($q) => $q->where('is_active', true)->where('status', 'active'));
    }

    private function tech(Technician $t): array
    {
        return [
            'id'      => $t->id,
            'user_id' => $t->user_id,
            'name'    => $t->user->name ?? null,
            'phone'   => $t->user->phone ?? null,
            'email'   => $t->user->email ?? null,
            'area'    => $t->area,
        ];
    }

    private function format(JobReassignment $r): array
    {
        $r->loadMissing(['fromTechnician.user', 'toTechnician.user', 'admin']);

        return [
            'id'            => $r->id,
            'job_id'        => $r->job_id,
            'request_id'    => $r->request_id,
            'job_status'    => $r->job_status,
            'from'          => $r->fromTechnician ? $this->tech($r->fromTechnician) : null,
            'to'            => $r->toTechnician ? $this->tech($r->toTechnician) : null,
            'reassigned_by' => $r->admin?->name,
            'description'   => $r->description,
            'attachments'   => collect($r->attachments ?? [])->map(fn ($f, $i) => [
                'index' => $i,
                'name'  => $f['name'],
                'size'  => $f['size'],
                'url'   => url("api/v4/admin/job-reassignments/{$r->id}/attachments/{$i}"),
            ])->values(),
            'created_at'    => $r->created_at?->toIso8601String(),
        ];
    }
}