<?php

namespace App\Services;

use App\Models\Notification;
use App\Models\User;
use App\Notifications\FundiAccountApproved;
use Illuminate\Support\Facades\Log;
use Throwable;

/**
 * Sends the "your fundi account is approved" message on every channel:
 *   1. In-app notification (notifications table) + FCM push
 *   2. SMS   (via SmsNotificationService → RafikiSMS, logged in sms_logs)
 *   3. Email (via the FundiAccountApproved notification + Blade view)
 *
 * Call it AFTER the approval transaction has committed. Every channel is
 * wrapped in its own try/catch, so one failing channel never blocks the
 * others and never undoes the approval.
 */
class ApprovalNotificationService
{
    public const LOGIN_HINT = 'Log in to the app for more details.';

    public function __construct(protected SmsNotificationService $sms)
    {
    }

    /**
     * Accepts both call styles:
     *   notifyApproved($user, $technicianId, 'approved')
     *   notifyApproved($user, null, $technicianId, 'verified')   // TechnicianController
     *
     * @return array{in_app: bool, sms: bool, email: bool}
     */
    public function notifyApproved(
        User $user,
        mixed $technicianId = null,
        mixed $context = 'approved',
        mixed $event = null
    ): array {
        if (is_int($context) || (is_string($context) && ctype_digit($context))) {
            $technicianId = $technicianId ?? (int) $context;
            $context      = is_string($event) && $event !== '' ? $event : 'approved';
        }

        $technicianId = $technicianId === null ? null : (int) $technicianId;
        $verified     = $context === 'verified';

        $title = $verified ? 'Account Verified 🎉' : 'Account Approved 🎉';
        $type  = $verified ? 'technician_verified' : 'technician_approved';

        $verb = $verified ? 'verified' : 'approved';
        $body = "Your fundi account has been {$verb}! " . self::LOGIN_HINT;

        $data = ['technician_id' => $technicianId];

        $result = [
            'in_app' => $this->sendInApp($user, $title, $body, $type, $data),
            'sms'    => $this->sendSms($user),
            'email'  => $this->sendEmail($user),
        ];

        Log::info('Approval notifications dispatched', ['user_id' => $user->id] + $result);

        return $result;
    }

    // ──────────────────────────────────────────────
    // CHANNELS
    // ──────────────────────────────────────────────

    /** In-app row + FCM push. Title/body are sanitized: never empty or numeric. */
    protected function sendInApp(User $user, string $title, string $body, string $type, array $data): bool
    {
        try {
            $cleanTitle = (trim($title) !== '' && !is_numeric($title))
                ? trim($title) : config('app.name', 'NearbyFundi');

            $cleanBody = (trim($body) !== '' && !is_numeric($body))
                ? trim($body) : 'You have a new update. ' . self::LOGIN_HINT;

            $notification = Notification::create([
                'user_id' => $user->id,
                'title'   => $cleanTitle,
                'body'    => $cleanBody,
                'type'    => $type,
                'data'    => json_encode($data),
                'is_read' => false,
            ]);

            app(FcmService::class)->sendFromNotification($notification->fresh('user'));

            return true;
        } catch (Throwable $e) {
            Log::error('Approval in-app/FCM notification failed', [
                'user_id' => $user->id,
                'error'   => $e->getMessage(),
            ]);
            return false;
        }
    }

    protected function sendSms(User $user): bool
    {
        try {
            $result = $this->sms->notifyFundiApproved($user);
            $ok     = (bool) ($result['success'] ?? false);

            if (!$ok) {
                Log::warning('Approval SMS not delivered', ['user_id' => $user->id, 'result' => $result]);
            }

            return $ok;
        } catch (Throwable $e) {
            Log::error('Approval SMS failed', ['user_id' => $user->id, 'error' => $e->getMessage()]);
            return false;
        }
    }

    /** Email is optional at registration, so skip quietly when there is none. */
    protected function sendEmail(User $user): bool
    {
        if (empty($user->email)) {
            return false;
        }

        try {
            $user->notify(new FundiAccountApproved()); // 1-day trial, matches the SMS
            return true;
        } catch (Throwable $e) {
            Log::error('Approval email failed', ['user_id' => $user->id, 'error' => $e->getMessage()]);
            return false;
        }
    }
}