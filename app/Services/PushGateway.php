<?php

namespace App\Services;

use App\Models\User;
use Illuminate\Support\Facades\Log;

/**
 * Single entry point for pushes that originate OUTSIDE the existing
 * Notification-row flow (internal endpoint, jobs, scripts, controllers).
 *
 * Never throws: a push problem must not break the caller's main action.
 * Always returns: success, skipped, sent, failed, error.
 */
class PushGateway
{
    public function __construct(private FcmService $fcm) {}

    public function toUser(
        User $user,
        string $title,
        string $body,
        string $type = 'general',
        array $data = [],
        ?string $deepLink = null
    ): array {
        try {
            $result = $this->fcm->sendToUser($user, $title, $body, $type, $data, $deepLink);
        } catch (\Throwable $e) {
            Log::error('PushGateway send threw', [
                'user_id' => $user->id,
                'type'    => $type,
                'error'   => $e->getMessage(),
            ]);

            return [
                'success' => false,
                'skipped' => false,
                'sent'    => 0,
                'failed'  => 0,
                'error'   => $e->getMessage(),
            ];
        }

        if (!($result['success'] ?? false)) {
            Log::info('PushGateway push not delivered', [
                'user_id' => $user->id,
                'type'    => $type,
                'skipped' => $result['skipped'] ?? false,
                'reason'  => $result['error'] ?? 'unknown',
            ]);
        }

        return $result;
    }

    public function toUserId(
        int $userId,
        string $title,
        string $body,
        string $type = 'general',
        array $data = [],
        ?string $deepLink = null
    ): array {
        $user = User::find($userId);

        if (!$user) {
            return [
                'success' => false,
                'skipped' => true,
                'sent'    => 0,
                'failed'  => 0,
                'error'   => 'User not found',
            ];
        }

        return $this->toUser($user, $title, $body, $type, $data, $deepLink);
    }
}