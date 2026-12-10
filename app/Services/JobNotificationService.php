<?php

namespace App\Services;

use App\Models\Job;
use App\Models\Notification;
use App\Models\User;
use App\Support\UserMailer;
use Illuminate\Support\Facades\Log;
use Throwable;

/**
 * Job events reach the user on every channel they have:
 *   in-app row + push, email (all events), SMS (completion code).
 * Each channel is isolated: one failing never blocks the others.
 */
class JobNotificationService
{
    public function __construct(
        protected SmsNotificationService $smsNotificationService
    ) {}

    public function jobStarted(Job $job): void
    {
        $job->loadMissing(['technician.user', 'customer', 'request.service']);

        $this->deliver(
            $job->technician?->user?->id,
            'job_started',
            'New job started',
            "{$job->customer?->name} started job {$job->job_number}.",
            $job,
            false,
            [
                'key'     => 'job_started',
                'replace' => ['job' => $job->job_number, 'customer' => (string) $job->customer?->name],
                'rows'    => $this->rows($job),
            ]
        );
    }

    /** Sends the 6-digit completion code by SMS and email (to the customer). */
    public function completionCode(Job $job, string $plainOtp): bool
    {
        $job->loadMissing(['customer', 'request.service']);

        $customerName = $job->customer->name ?? 'Customer';
        $serviceName  = $job->request->service->name ?? 'Service';
        $jobNumber    = $job->job_number;

        $message = "NearbyFundi: Verification code for {$customerName} and service {$serviceName} (Job #{$jobNumber}) is {$plainOtp}. Valid for 10 minutes. Provide it to your customer for mark job as completed.";

        return $this->deliver(
            $job->customer_id,
            'job_completion_code',
            'Job completion code',
            $message,
            $job,
            true,
            [
                'key'     => 'job_code',
                'replace' => ['job' => $jobNumber, 'service' => $serviceName],
                'rows'    => $this->rows($job),
                'extra'   => ['code' => $plainOtp, 'tone' => 'warning'],
            ]
        );
    }

    public function jobCompleted(Job $job): void
    {
        $job->loadMissing(['technician.user', 'customer', 'request.service']);

        $this->deliver(
            $job->technician?->user?->id,
            'job_completed',
            'Job completed',
            "Job {$job->job_number} has been marked as completed.",
            $job,
            false,
            [
                'key'     => 'job_completed_fundi',
                'replace' => ['job' => $job->job_number],
                'rows'    => $this->rows($job),
                'extra'   => ['tone' => 'success'],
            ]
        );

        $this->deliver(
            $job->customer_id,
            'job_completed',
            'Job completed',
            "Job {$job->job_number} has been confirmed complete.",
            $job,
            false,
            [
                'key'     => 'job_completed_customer',
                'replace' => ['job' => $job->job_number],
                'rows'    => $this->rows($job),
                'extra'   => ['tone' => 'success'],
            ]
        );
    }

    /** @return array<string,mixed> label key => value (see lang mail.rows) */
    private function rows(Job $job): array
    {
        return [
            'job_number' => $job->job_number,
            'service'    => $job->request?->service?->name,
            'customer'   => $job->customer?->name,
            'fundi'      => $job->technician?->user?->name,
        ];
    }

    /**
     * @param array{key:string,replace?:array,rows?:array,extra?:array}|null $mail
     */
    private function deliver(
        ?int $userId,
        string $type,
        string $title,
        string $body,
        Job $job,
        bool $sendSms = false,
        ?array $mail = null
    ): bool {
        if (!$userId) {
            return false;
        }

        $success = true;

        // 1) in-app + push
        try {
            $notification = Notification::create([
                'user_id' => $userId,
                'title'   => $title,
                'body'    => $body,
                'type'    => $type,
                'data'    => json_encode(['job_id' => $job->id, 'job_number' => $job->job_number]),
                'is_read' => false,
            ]);

            app(FcmService::class)->sendFromNotification($notification->fresh('user'));
        } catch (Throwable $e) {
            Log::error('Job in-app/FCM notification failed safely', [
                'user_id' => $userId,
                'error'   => $e->getMessage(),
            ]);
        }

        // 2) SMS
        if ($sendSms) {
            try {
                $user = User::find($userId);
                if ($user) {
                    $smsResult = $this->smsNotificationService->notifyJobCompletionCode($user, $job, $body);
                    $success   = (bool) ($smsResult['success'] ?? false);
                }
            } catch (Throwable $e) {
                Log::error('Job SMS notification dispatch failed', [
                    'user_id' => $userId,
                    'error'   => $e->getMessage(),
                ]);
                $success = false;
            }
        }

        // 3) email (skipped quietly when the user has none)
        $emailOk = false;
        if ($mail) {
            try {
                $emailOk = UserMailer::send(
                    User::find($userId),
                    $mail['key'],
                    $mail['replace'] ?? [],
                    $mail['rows'] ?? [],
                    $mail['extra'] ?? []
                );
            } catch (Throwable $e) {
                Log::error('Job email failed', ['user_id' => $userId, 'error' => $e->getMessage()]);
            }
        }

        // The code counts as delivered when SMS OR email worked.
        if ($sendSms && !$success && $emailOk) {
            $success = true;
        }

        return $success;
    }
}