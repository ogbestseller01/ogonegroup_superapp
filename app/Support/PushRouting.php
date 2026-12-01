<?php

namespace App\Support;

use App\Models\User;

/**
 * Routing metadata added to EVERY push so OG Plus knows where a tap must go:
 *   OG Plus -> mini_app -> sub_app -> deep_link
 */
final class PushRouting
{
    public const MINI_NEARBY_FUNDI = 'nearby_fundi';
    public const MINI_OG_PLUS      = 'og_plus';
    public const SUB_FUNDI_APP     = 'fundi_app';

    /** type => deep_link inside the mini app (extend freely). */
    private const LINKS = [
        'new_request'         => '/requests',
        'request_accepted'    => '/requests',
        'request_rejected'    => '/requests',
        'request_in_progress' => '/requests',
        'request_completed'   => '/requests',
        'request_on_the_way'  => '/requests',
        'request_arrived'     => '/requests',
        'request_cancelled'   => '/requests',
        'chat_message'        => '/chat',
        'post_comment'        => '/blog',
        'post_like'           => '/blog',
        'new_post'            => '/blog',
        'profile_update'      => '/profile',
    ];

    /**
     * @return array<string,string> routing keys (all values are strings)
     */
    public static function meta(User $user, string $type, array $data = [], ?string $deepLink = null): array
    {
        // System updates belong to OG Plus itself: tap just opens the super app.
        if ($type === 'system_update') {
            return [
                'target_user_id' => (string) $user->id,
                'mini_app'       => self::MINI_OG_PLUS,
                'sub_app'        => '',
                'deep_link'      => $deepLink ?: '/system-updates',
                'type'           => $type,
                'priority'       => 'high',
            ];
        }

        try {
            $isFundi = $user->hasRole('FUNDI');
        } catch (\Throwable $e) {
            $isFundi = false;
        }

        $existing = isset($data['deep_link']) && is_scalar($data['deep_link'])
            ? trim((string) $data['deep_link'])
            : '';

        $link = $deepLink
            ?: ($existing !== '' ? $existing : (self::LINKS[$type] ?? '/notifications'));

        return [
            'target_user_id' => (string) $user->id,
            'mini_app'       => self::MINI_NEARBY_FUNDI,
            'sub_app'        => $isFundi ? self::SUB_FUNDI_APP : '', // '' = stay in NearbyFundi
            'deep_link'      => $link,
            'type'           => $type,
            'priority'       => 'high',
        ];
    }
}