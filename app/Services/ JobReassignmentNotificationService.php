<?php

namespace App\Services;

use App\Models\JobReassignment;
use App\Models\Notification;
use App\Models\User;
use Illuminate\Support\Facades\Log;
use Throwable;

/**
 * Notifications for a reassigned job. Sent to:
 *   - the technician the job moved TO
 *   - the customer who owns the job
 * Each gets an in-app row and an FCM push. One failing never stops the other.
 */
class JobReassignmentNotificationService
{
    public const TYPE_TECHNICIAN = 'job_reassigned';
    public const TYPE_CUSTOMER   = 'job_technician_changed';

    public const LOGIN_HINT = 'Log in to the app for more details.';

    public function __construct(protected FcmService $fcm)
    {
    }

    public function send(int $reassignmentId): void
    {
        $record = JobReassignment::with([
            'job.customer.roles',              // PushRouting calls hasRole()
            'toTechnician.user.roles',
        ])->find($reassignmentId);

        if (!$record || !$record->job) {
            Log::warning('Reassignment notification skipped: record or job missing', [
                'reassignment_id' => $reassignmentId,
            ]);
            return;
        }

        $job       = $record->job;
        $techUser  = $record->toTechnician?->user;
        $customer  = $job->customer;
        $jobNumber = $job->job_number ?: "#{$job->id}";
        $techName  = trim((string) ($techUser?->name ?? '')) ?: 'a new technician';

        $data = [
            'job_id'          => $job->id,
            'job_number'      => $job->job_number,
            'request_id'      => $record->request_id,
            'reassignment_id' => $record->id,
            'technician_id'   => $record->to_technician_id,
        ];

        // The internal reassignment description is deliberately not included.
        $this->notify(
            $techUser,
            self::TYPE_TECHNICIAN,
            'New job assigned 🔧',
            "Job {$jobNumber} has been reassigned to you. " . self::LOGIN_HINT,
            $data,
            $record->id
        );

        $this->notify(
            $customer,
            self::TYPE_CUSTOMER,
            'Your technician has changed 🔄',
            "Job {$jobNumber} is now assigned to {$techName}. " . self::LOGIN_HINT,
            $data,
            $record->id
        );
    }

    private function notify(
        ?User $user,
        string $type,
        string $title,
        string $body,
        array $data,
        int $reassignmentId
    ): void {
        if (!$user) {
            Log::warning('Reassignment notification skipped: user missing', [
                'reassignment_id' => $reassignmentId,
                'type'            => $type,
            ]);
            return;
        }

        try {
            // 1) in-app
            $notification = Notification::create([
                'user_id' => $user->id,
                'title'   => $title,
                'body'    => $body,
                'type'    => $type,
                'data'    => $data,
                'is_read' => false,
            ]);

            // 2) push (badge is computed AFTER the row exists)
            $notification->setRelation('user', $user);
            $pushed = $this->fcm->sendFromNotification($notification);

            Log::info('Reassignment notification processed', [
                'reassignment_id' => $reassignmentId,
                'user_id'         => $user->id,
                'type'            => $type,
                'pushed'          => $pushed,
            ]);
        } catch (Throwable $e) {
            Log::warning('Reassignment notification failed', [
                'reassignment_id' => $reassignmentId,
                'user_id'         => $user->id,
                'type'            => $type,
                'error'           => $e->getMessage(),
            ]);
        }
    }
}