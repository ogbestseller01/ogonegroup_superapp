<?php

namespace App\Services;

use App\Mail\FundiAccountApprovedMail;
use App\Models\Notification;
use App\Models\User;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;
use Throwable;

/**
 * Sends the "your fundi account is approved" message on every channel:
 * in-app + FCM push, SMS and email. Call it AFTER the approval has committed.
 * A failing channel never blocks the others or undoes the approval.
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
     *   notifyApproved($user, null, $technicianId, 'verified')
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
        $verb  = $verified ? 'verified' : 'approved';
        $body  = "Your fundi account has been {$verb}! " . self::LOGIN_HINT;

        $result = [
            'in_app' => $this->sendInApp($user, $title, $body, $type, ['technician_id' => $technicianId]),
            'sms'    => $this->sendSms($user),
            'email'  => $this->sendEmail($user),
        ];

        Log::info('Approval notifications dispatched', ['user_id' => $user->id] + $result);

        return $result;
    }

    /** A token saved when the user was first created is not linked automatically. */
    protected function linkDeviceToken(User $user): void
    {
        try {
            if ($user->fcm_device_token) {
                $user->linkSuperAppToken($user->fcm_device_token);
            }
        } catch (Throwable $e) {
            Log::warning('Approval token link failed', ['user_id' => $user->id, 'error' => $e->getMessage()]);
        }
    }

    /** In-app row + FCM push. */
    protected function sendInApp(User $user, string $title, string $body, string $type, array $data): bool
    {
        try {
            $this->linkDeviceToken($user);

            $notification = Notification::create([
                'user_id' => $user->id,
                'title'   => $title,
                'body'    => $body,
                'type'    => $type,
                'data'    => $data, // the model casts this to JSON itself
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
            Mail::to($user->email)->send(new FundiAccountApprovedMail((string) $user->name));
            return true;
        } catch (Throwable $e) {
            Log::error('Approval email failed', ['user_id' => $user->id, 'error' => $e->getMessage()]);
            return false;
        }
    }
}