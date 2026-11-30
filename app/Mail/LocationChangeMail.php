<?php

namespace App\Mail;

use Illuminate\Mail\Mailable;

/** Template: resources/views/emails/location-change.blade.php */
class LocationChangeMail extends Mailable
{
    // "mailSubject" and "content" avoid clashing with Mailable's own properties.
    public function __construct(public string $mailSubject, public array $content)
    {
    }

    public function build()
    {
        return $this->subject($this->mailSubject)
            ->view('emails.location-change')
            ->with(['m' => $this->content]);
    }
}
