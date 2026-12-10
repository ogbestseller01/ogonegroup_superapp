<?php

namespace App\Mail;

use Illuminate\Bus\Queueable;
use Illuminate\Mail\Mailable;
use Illuminate\Queue\SerializesModels;

// Deliberately NOT ShouldQueue: the OTP must go out immediately.
class OtpMail extends Mailable
{
    use Queueable, SerializesModels;

    public string $otp;
    public string $email;
    public string $name;
    public string $type;
    public ?string $url;
    public ?string $resetUrl = null;
    public int $expiresIn;

    public function __construct(
        string $otp,
        string $email,
        string $name,
        string $type,
        ?string $url = null,
        int $expiresIn = 10
    ) {
        $this->otp       = $otp;
        $this->email     = $email;
        $this->name      = $name;
        $this->type      = $type;
        $this->url       = $url;
        $this->expiresIn = $expiresIn;

        if ($type === 'password_reset') {
            $this->resetUrl = config('app.frontend_url') . '/reset-password?email=' . urlencode($email);
        }
    }

    public function build()
    {
        $subject = $this->type === 'password_reset'
            ? 'Password Reset OTP - NearbyFundi'
            : 'Verify Your Email - NearbyFundi';

        return $this->subject($subject)->view('emails.otp');
    }
}