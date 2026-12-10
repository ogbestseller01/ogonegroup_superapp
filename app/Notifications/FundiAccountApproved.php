<?php
// app/Notifications/FundiAccountApproved.php

namespace App\Notifications;

use Carbon\Carbon;
use Illuminate\Bus\Queueable;
use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;

/**
 * Email sent to a fundi when an admin approves their account.
 * Mail only: SMS and the in-app/push row are sent by ApprovalNotificationService.
 * Not queued: runs inline after the approval commit.
 */
class FundiAccountApproved extends Notification
{
    use Queueable;

    public function __construct(
        protected int $trialDays = 1,
        protected ?Carbon $expiresAt = null
    ) {
        $this->expiresAt ??= now()->addDays($this->trialDays);
    }

    public function via($notifiable): array
    {
        // Email is optional for fundis; no address, no mail channel.
        return empty($notifiable->email) ? [] : ['mail'];
    }

    public function toMail($notifiable): MailMessage
    {
        $appName = config('app.name', 'Nearbyfundi');

        return (new MailMessage)
            ->subject("Your {$appName} account is approved")
            ->view('emails.fundi-approved', [
                'name'      => $notifiable->name,
                'appName'   => $appName,
                'trialDays' => $this->trialDays,
                'expiresAt' => $this->expiresAt,
                'appUrl'    => config('app.frontend_url'),
            ]);
    }
}