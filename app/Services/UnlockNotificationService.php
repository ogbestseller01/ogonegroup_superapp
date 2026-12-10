<?php

namespace App\Services;

use App\Mail\FundiUnlockedMail;
use App\Models\Notification;
use App\Models\User;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;
use Throwable;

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

            $user->loadMissing('roles'); // push routing calls hasRole()

            $notification = Notification::create([
                'user_id' => $user->id,
                'title'   => $text['title'],
                'body'    => $text['body'],
                'type'    => 'technician_unlocked',
                'data'    => ['technician_id' => $technicianId],
                'is_read' => false,
            ]);

            $notification->setRelation('user', $user);

            app(FcmService::class)->sendFromNotification($notification);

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
            Mail::to($user->email)->send(new FundiUnlockedMail($user));
            return true;
        } catch (Throwable $e) {
            Log::error('Unlock email failed', ['user_id' => $user->id, 'error' => $e->getMessage()]);
            return false;
        }
    }
}