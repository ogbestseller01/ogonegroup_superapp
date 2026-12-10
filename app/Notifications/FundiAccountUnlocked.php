<?php

namespace App\Notifications;

use App\Services\UnlockNotificationService;
use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;

class FundiAccountUnlocked extends Notification
{
    private const VIEW = 'emails.fundi-account-unlocked';

    public function via($notifiable): array
    {
        return ['mail'];
    }

    public function toMail($notifiable): MailMessage
    {
        $locale = $notifiable->locale ?? 'en';
        $text   = UnlockNotificationService::text($locale);

        return (new MailMessage)
            ->subject($text['title'])
            ->view(self::VIEW, ['m' => [
                'locale'   => $locale,
                'tone'     => 'success',
                'section'  => $locale === 'sw' ? 'Usalama wa akaunti' : 'Account security',
                'title'    => $text['title'],
                'greeting' => ($locale === 'sw' ? 'Habari ' : 'Hello ') . $notifiable->name . ',',
                'intro'    => $text['body'],
            ]]);
    }
}