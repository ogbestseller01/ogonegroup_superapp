<?php

namespace App\Mail;

use Illuminate\Bus\Queueable;
use Illuminate\Mail\Mailable;
use Illuminate\Queue\SerializesModels;

/**
 * Verification code email sent when a CUSTOMER signs up.
 * Not queued: runs inline and is wrapped in try/catch by the controller.
 */
class CustomerOtpMail extends Mailable
{
    use Queueable, SerializesModels;

    private const TEXT = [
        'en' => [
            'subject'    => 'Your :app verification code',
            'badge'      => 'Verification',
            'title'      => 'Verify your account',
            'greeting'   => 'Hello :name,',
            'intro'      => 'Welcome to :app! Use the code below to verify your account.',
            'code_label' => 'Your verification code',
            'expires'    => 'This code expires in :minutes minutes.',
            'button'     => 'Verify my account',
            'security'   => 'Never share this code with anyone. If you did not create an account, you can ignore this email.',
            'footer'     => 'This is an automated message from :app. Please do not reply.',
        ],
        'sw' => [
            'subject'    => 'Msimbo wako wa uthibitisho wa :app',
            'badge'      => 'Uthibitisho',
            'title'      => 'Thibitisha akaunti yako',
            'greeting'   => 'Habari :name,',
            'intro'      => 'Karibu :app! Tumia msimbo ulio hapa chini kuthibitisha akaunti yako.',
            'code_label' => 'Msimbo wako wa uthibitisho',
            'expires'    => 'Msimbo huu unaisha baada ya dakika :minutes.',
            'button'     => 'Thibitisha akaunti yangu',
            'security'   => 'Usimpe mtu yeyote msimbo huu. Kama hukufungua akaunti, puuza barua pepe hii.',
            'footer'     => 'Huu ni ujumbe wa moja kwa moja kutoka :app. Tafadhali usijibu.',
        ],
    ];

    public function __construct(
        public string $name,
        public string $otp,
        public string $lang = 'en',
        public int $minutes = 10,
        public ?string $verifyUrl = null
    ) {
        $this->lang = $lang === 'sw' ? 'sw' : 'en';
    }

    public function build()
    {
        $appName = (string) config('app.name', 'Nearby Fundi');
        $t       = self::TEXT[$this->lang];

        $swap = [
            ':app'     => $appName,
            ':name'    => $this->name,
            ':minutes' => (string) $this->minutes,
        ];

        $text = array_map(fn ($line) => strtr($line, $swap), $t);

        return $this->subject($text['subject'])
            ->view('emails.customer-otp')
            ->with([
                'lang'      => $this->lang,
                'appName'   => $appName,
                't'         => $text,
                'otp'       => $this->otp,
                'verifyUrl' => $this->verifyUrl,
            ]);
    }
}