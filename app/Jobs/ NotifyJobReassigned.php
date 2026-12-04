<?php

namespace App\Jobs;

use App\Services\JobReassignmentNotificationService;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Bus\Dispatchable;
use Illuminate\Queue\InteractsWithQueue;
use Illuminate\Queue\SerializesModels;

/** Notifies the new technician and the customer after a job is reassigned. */
class NotifyJobReassigned implements ShouldQueue
{
    use Dispatchable, InteractsWithQueue, Queueable, SerializesModels;

    public int $tries   = 1;
    public int $timeout = 120;

    public function __construct(public int $reassignmentId)
    {
    }

    public function handle(JobReassignmentNotificationService $notifier): void
    {
        $notifier->send($this->reassignmentId);
    }
}