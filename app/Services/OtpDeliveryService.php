<?php

namespace App\Services;

use App\Mail\OtpMail;
use App\Models\Otp;
use App\Models\SmsLog;
use App\Models\User;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;
use Throwable;

/**
 * Delivers an OTP over SMS AND email.
 *
 * Rules:
 *   • Phone present → SMS.
 *   • Email present → email too (whether or not SMS worked).
 *   • The result says exactly what happened: both / sms_only / email_only / none,
 *     which channel failed, and a ready-to-show message (en / sw).
 *
 * Never throws.
 */
class OtpDeliveryService
{
    public function __construct(protected RafikiSmsService $smsService)
    {
    }

    /**
     * @return array{
     *   success: bool,
     *   status: 'both'|'sms_only'|'email_only'|'none',
     *   channel: 'sms'|'email'|'failed',
     *   otp_channel: 'sms'|'email'|'failed',
     *   otp_sent_to: ?string,
     *   sms_sent: bool,
     *   email_sent: bool,
     *   failed_channels: array<int,string>,
     *   message: string
     * }
     */
    public function deliver(User $user, Otp $otp, ?string $verificationUrl = null): array
    {
        $code     = $this->resolveCode($otp);
        $hasPhone = !empty($user->phone);
        $hasEmail = !empty($user->email);

        $smsSent   = false;
        $emailSent = false;
        $failed    = [];

        if ($code === null) {
            Log::error('OTP delivery skipped: no usable code', [
                'user_id' => $user->id,
                'type'    => $otp->type,
            ]);

            $hasPhone && $failed[] = 'sms';
            $hasEmail && $failed[] = 'email';

            return $this->result($user, false, false, $failed);
        }

        // ── 1) SMS ───────────────────────────────────────────────
        if ($hasPhone) {
            $smsError = $this->trySms($user, $otp, $code);

            if ($smsError === null) {
                $smsSent = true;
            } else {
                $failed[] = 'sms';
                Log::warning('OTP SMS delivery failed', [
                    'user_id' => $user->id,
                    'phone'   => $user->phone,
                    'error'   => $smsError,
                ]);
            }
        }

        // ── 2) Email (always tried when the user has one) ────────
        if ($hasEmail) {
            $emailError = $this->tryEmail($user, $otp, $code);

            if ($emailError === null) {
                $emailSent = true;
            } else {
                $failed[] = 'email';
            }
        }

        return $this->result($user, $smsSent, $emailSent, $failed);
    }

    // ────────────────────────────────────────────────────────
    // Result + message
    // ────────────────────────────────────────────────────────

    private function result(User $user, bool $smsSent, bool $emailSent, array $failed): array
    {
        $hasPhone = !empty($user->phone);
        $hasEmail = !empty($user->email);

        $status = match (true) {
            $smsSent && $emailSent => 'both',
            $smsSent               => 'sms_only',
            $emailSent             => 'email_only',
            default                => 'none',
        };

        $messageKey = match (true) {
            $smsSent && $emailSent  => 'both',
            $smsSent && $hasEmail   => 'sms_email_failed',
            $smsSent                => 'sms_only',
            $emailSent && $hasPhone => 'email_sms_failed',
            $emailSent              => 'email_only',
            default                 => 'none',
        };

        $locale  = $user->locale === 'sw' ? 'sw' : 'en';
        $replace = ['phone' => (string) $user->phone, 'email' => (string) $user->email];

        $message = trans("mail.otp.{$messageKey}", $replace, $locale);
        if ($message === "mail.otp.{$messageKey}") {
            $message = trans("mail.otp.{$messageKey}", $replace, 'en');
        }

        $channel = $smsSent ? 'sms' : ($emailSent ? 'email' : 'failed');

        return [
            'success'         => $smsSent || $emailSent,
            'status'          => $status,
            'channel'         => $channel,
            'otp_channel'     => $channel,
            'otp_sent_to'     => $smsSent ? $user->phone : ($emailSent ? $user->email : null),
            'sms_sent'        => $smsSent,
            'email_sent'      => $emailSent,
            'failed_channels' => array_values(array_unique($failed)),
            'message'         => $message,
        ];
    }

    /**
     * The plain code. Normal flows set $otp->plain_otp. Rows created with a
     * plain numeric code (admin-created users) are handled too; a bcrypt hash
     * is never usable as a code.
     */
    private function resolveCode(Otp $otp): ?string
    {
        if (!empty($otp->plain_otp)) {
            return (string) $otp->plain_otp;
        }

        $stored = (string) $otp->otp;

        return preg_match('/^\d{4,8}$/', $stored) ? $stored : null;
    }

    private function minutes(Otp $otp): int
    {
        return method_exists($otp, 'getRemainingMinutes')
            ? max(1, (int) $otp->getRemainingMinutes())
            : 10;
    }

    // ────────────────────────────────────────────────────────
    // SMS
    // ────────────────────────────────────────────────────────

    /** @return string|null null on success, error message on failure */
    protected function trySms(User $user, Otp $otp, string $code): ?string
    {
        $phone = $this->formatPhoneNumber($user->phone);

        if (!$phone) {
            return 'Invalid phone number format';
        }

        $message = $this->buildSmsMessage($otp, $code);

        try {
            $result = $this->smsService->sendSms($phone, $message);

            $isSuccess = ($result['success'] ?? false) === true
                || ($result['status'] ?? '') === 'success'
                || !empty($result['message_id'])
                || !empty($result['id']);

            try {
                SmsLog::create([
                    'user_id'       => $user->id,
                    'recipient'     => $phone,
                    'message'       => '[OTP hidden]', // every message here carries a code
                    'status'        => $isSuccess ? 'sent' : 'failed',
                    'message_id'    => $result['message_id'] ?? $result['id'] ?? null,
                    'response_data' => $result,
                    'error_message' => $isSuccess ? null : ($result['message'] ?? 'SMS dispatch failed.'),
                ]);
            } catch (Throwable $logEx) {
                Log::warning('SmsLog write failed (SMS attempt already done)', [
                    'user_id' => $user->id,
                    'error'   => $logEx->getMessage(),
                ]);
            }

            if ($isSuccess) {
                Log::info('OTP SMS sent', ['user_id' => $user->id, 'phone' => $phone, 'type' => $otp->type]);
                return null;
            }

            return $result['message'] ?? 'SMS dispatch failed.';
        } catch (Throwable $e) {
            try {
                SmsLog::create([
                    'user_id'       => $user->id,
                    'recipient'     => $phone,
                    'message'       => '[OTP hidden]',
                    'status'        => 'failed',
                    'error_message' => $e->getMessage(),
                ]);
            } catch (Throwable $logEx) {
                Log::warning('SmsLog write failed on SMS exception', [
                    'user_id' => $user->id,
                    'error'   => $logEx->getMessage(),
                ]);
            }

            return $e->getMessage();
        }
    }

    protected function buildSmsMessage(Otp $otp, string $code): string
    {
        $minutes = $this->minutes($otp);

        return match ($otp->type) {
            Otp::TYPE_EMAIL_VERIFICATION,
            Otp::TYPE_REGISTRATION =>
                "Nearbyfundi: Your verification code is {$code}. It expires in {$minutes} minutes. Never share it.",

            Otp::TYPE_PASSWORD_RESET =>
                "Nearbyfundi: Your password reset code is {$code}. It expires in {$minutes} minutes.",

            Otp::TYPE_PHONE_VERIFICATION =>
                "Nearbyfundi: Your phone verification code is {$code}. It expires in {$minutes} minutes.",

            Otp::TYPE_LOGIN_OTP =>
                "Nearbyfundi: Your login code is {$code}. It expires in {$minutes} minutes.",

            default =>
                "Nearbyfundi: Your code is {$code}. It expires in {$minutes} minutes.",
        };
    }

    // ────────────────────────────────────────────────────────
    // Email
    // ────────────────────────────────────────────────────────

    /** @return string|null null on success, error message on failure */
    protected function tryEmail(User $user, Otp $otp, string $code): ?string
    {
        try {
            Mail::to($user->email)->send(new OtpMail(
                $code,
                $user->email,
                (string) ($user->name ?: 'there'),
                (string) $otp->type,
                null,
                $this->minutes($otp)
            ));

            Log::info('OTP email sent', ['user_id' => $user->id, 'email' => $user->email]);

            return null;
        } catch (Throwable $e) {
            Log::error('OTP email delivery failed', [
                'user_id' => $user->id,
                'email'   => $user->email,
                'error'   => $e->getMessage(),
            ]);

            return $e->getMessage();
        }
    }

    // ────────────────────────────────────────────────────────
    // Phone normalization (unchanged)
    // ────────────────────────────────────────────────────────

    protected function formatPhoneNumber(?string $phone): ?string
    {
        if (empty($phone)) {
            return null;
        }

        $phone      = preg_replace('/[^0-9+]/', '', trim($phone));
        $cleanPhone = ltrim($phone, '+');

        if (str_starts_with($cleanPhone, '0')) {
            $cleanPhone = '255' . substr($cleanPhone, 1);
        } elseif (strlen($cleanPhone) === 9
            && (str_starts_with($cleanPhone, '6') || str_starts_with($cleanPhone, '7'))) {
            $cleanPhone = '255' . $cleanPhone;
        }

        if (strlen($cleanPhone) < 7 || strlen($cleanPhone) > 15) {
            Log::warning('Invalid international phone number length', [
                'original'  => $phone,
                'formatted' => $cleanPhone,
                'length'    => strlen($cleanPhone),
            ]);
            return null;
        }

        return $cleanPhone;
    }
}