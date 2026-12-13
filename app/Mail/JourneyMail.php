<?php

namespace App\Mail;

use Illuminate\Mail\Mailable;

/** Template: resources/views/emails/journey.blade.php */
class JourneyMail extends Mailable
{
    public function __construct(public string $mailSubject, public array $content)
    {
    }

    public function build()
    {
        return $this->subject($this->mailSubject)
            ->view('emails.journey')
            ->with(['m' => $this->content]);
    }
}