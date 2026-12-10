<?php

namespace App\Mail;

use App\Models\User;
use App\Services\UnlockNotificationService;
use Illuminate\Bus\Queueable;
use Illuminate\Mail\Mailable;
use Illuminate\Queue\SerializesModels;

class FundiUnlockedMail extends Mailable
{
    use Queueable, SerializesModels;

    public function __construct(public User $user)
    {
    }

    public function build()
    {
        $locale = $this->user->locale === 'sw' ? 'sw' : 'en';
        $text   = UnlockNotificationService::text($locale);

        return $this->subject($text['title'])
            // CHANGE 'emails.notification' to the view name that LocationChangeMail uses
            ->view('emails.notification', [
                'm' => [
                    'locale'   => $locale,
                    'section'  => $locale === 'sw' ? 'Taarifa' : 'Notification',
                    'title'    => $text['title'],
                    'greeting' => $locale === 'sw'
                        ? "Habari {$this->user->name},"
                        : "Hello {$this->user->name},",
                    'intro'    => $text['body'],
                    'tone'     => 'success',
                ],
            ]);
    }
}