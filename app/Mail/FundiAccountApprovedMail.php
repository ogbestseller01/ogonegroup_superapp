<?php

namespace App\Mail;

use Carbon\CarbonInterface;
use Illuminate\Bus\Queueable;
use Illuminate\Mail\Mailable;
use Illuminate\Mail\Mailables\Content;
use Illuminate\Mail\Mailables\Envelope;
use Illuminate\Queue\SerializesModels;

// Not ShouldQueue: sent immediately, no queue worker needed.
class FundiAccountApprovedMail extends Mailable
{
    use Queueable, SerializesModels;

    public function __construct(
        public string $name,
        public ?int $trialDays = null,
        public ?CarbonInterface $expiresAt = null
    ) {}

    public function envelope(): Envelope
    {
        return new Envelope(subject: 'Your fundi account is approved - NearbyFundi');
    }

    public function content(): Content
    {
        return new Content(
            view: 'emails.fundi-approved',
            with: [
                'appName'   => 'NearbyFundi',
                'name'      => $this->name,
                'trialDays' => $this->trialDays,
                'expiresAt' => $this->expiresAt,
                'appUrl'    => config('app.frontend_url'),
            ],
        );
    }
}