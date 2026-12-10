<?php

namespace App\Services;

use App\Models\Notification;
use App\Models\User;
use App\Notifications\FundiAccountUnlocked;
use Illuminate\Support\Facades\Log;
use Throwable;

/**
 * "Your fundi account was unlocked" on every channel:
 *   1. In-app notification + FCM push
 *   2. SMS
 *   3. Email
 * Each channel has its own try/catch, so one failure never blocks the others.
 * Call it AFTER the unlock has been saved.
 */
class UnlockNotificationService
{
    public function __construct(protected SmsNotificationService $sms)
    {
    }

    /** @return array{in_app: bool, sms: bool, email: bool} */
    public function notifyUnlocked(User $user, ?int $technicianId = null): array
    {
        $result = [
            'in_app' => $this->sendInApp($user, $technicianId),
            'sms'    => $this->sendSms($user),
            'email'  => $this->sendEmail($user),
        ];

        Log::info('Unlock notifications dispatched', ['user_id' => $user->id] + $result);

        return $result;
    }

    public static function text(?string $locale): array
    {
        return $locale === 'sw'
            ? [
                'title' => 'Akaunti Imefunguliwa 🔓',
                'body'  => 'Akaunti yako ya fundi imefunguliwa. Sasa unaweza kuingia tena. Ingia kwenye programu kwa maelezo zaidi.',
            ]
            : [
                'title' => 'Account Unlocked 🔓',
                'body'  => 'Your fundi account has been unlocked. You can now log in again. Log in to the app for more details.',
            ];
    }

    protected function sendInApp(User $user, ?int $technicianId): bool
    {
        try {
            $text = self::text($user->locale);

            $notification = Notification::create([
                'user_id' => $user->id,
                'title'   => $text['title'],
                'body'    => $text['body'],
                'type'    => 'technician_unlocked',
                'data'    => json_encode(['technician_id' => $technicianId]),
                'is_read' => false,
            ]);

            app(FcmService::class)->sendFromNotification($notification->fresh('user'));

            return true;
        } catch (Throwable $e) {
            Log::error('Unlock in-app/FCM notification failed', [
                'user_id' => $user->id,
                'error'   => $e->getMessage(),
            ]);
            return false;
        }
    }

    protected function sendSms(User $user): bool
    {
        if (empty($user->phone)) {
            return false;
        }

        try {
            $result = $this->sms->notifyFundiUnlocked($user);
            $ok     = (bool) ($result['success'] ?? false);

            if (!$ok) {
                Log::warning('Unlock SMS not delivered', ['user_id' => $user->id, 'result' => $result]);
            }

            return $ok;
        } catch (Throwable $e) {
            Log::error('Unlock SMS failed', ['user_id' => $user->id, 'error' => $e->getMessage()]);
            return false;
        }
    }

    protected function sendEmail(User $user): bool
    {
        if (empty($user->email)) {
            return false;
        }

        try {
            $user->notify(new FundiAccountUnlocked());
            return true;
        } catch (Throwable $e) {
            Log::error('Unlock email failed', ['user_id' => $user->id, 'error' => $e->getMessage()]);
            return false;
        }
    }
}