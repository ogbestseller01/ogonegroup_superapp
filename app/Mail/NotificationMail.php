<?php

namespace App\Mail;

use Illuminate\Mail\Mailable;

/** Generic branded email. Template: resources/views/emails/notification.blade.php */
class NotificationMail extends Mailable
{
    // "mailSubject" and "content" avoid clashing with Mailable's own properties.
    public function __construct(public string $mailSubject, public array $content)
    {
    }

    public function build()
    {
        return $this->subject($this->mailSubject)
            ->view('emails.notification')
            ->with(['m' => $this->content]);
    }
}