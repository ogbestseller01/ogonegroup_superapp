<?php

namespace App\Services;

use App\Models\User;

/**
 * Single entry point for pushes that originate OUTSIDE the existing
 * Notification-row flow (internal endpoint, jobs, scripts).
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
        return $this->fcm->sendToUser($user, $title, $body, $type, $data, $deepLink);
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
            return ['success' => false, 'skipped' => true, 'sent' => 0, 'failed' => 0, 'error' => 'User not found'];
        }

        return $this->toUser($user, $title, $body, $type, $data, $deepLink);
    }
}