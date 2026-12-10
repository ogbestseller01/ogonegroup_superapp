<?php

namespace App\Support;

use App\Models\Notification;
use App\Models\TechnicianLocationChangeRequest;
use App\Models\TechnicianServiceChangeRequest;
use App\Models\User;
use App\Services\FcmService;
use Illuminate\Support\Facades\Log;
use Throwable;

/**
 * Sends the "request received / approved / rejected" pop-up to a fundi
 * (in-app row + FCM push). Text comes from lang/{en,sw}/fundi.php.
 *
 * - Never throws: a push problem must not break an approval.
 * - Works even when the fundi has no email.
 */
final class FundiDecisionPush
{
    public const KIND_LOCATION = 'location';
    public const KIND_SERVICE  = 'service';

    public const RECEIVED = 'received';
    public const APPROVED = 'approved';
    public const REJECTED = 'rejected';

    /** e.g. location_change_approved */
    public static function type(string $kind, string $decision): string
    {
        return "{$kind}_change_{$decision}";
    }

    /** @return array{0:string,1:string} [title, body] */
    public static function message(string $kind, string $decision, string $locale, array $replace = []): array
    {
        $locale = $locale === 'sw' ? 'sw' : 'en';
        $base   = "fundi.push.{$kind}.{$decision}";

        $title = trans("{$base}.title", $replace, $locale);
        $body  = trans("{$base}.body", $replace, $locale);

        if ($title === "{$base}.title" || $body === "{$base}.body") {
            $title = trans("{$base}.title", $replace, 'en');
            $body  = trans("{$base}.body", $replace, 'en');
        }

        if ($title === "{$base}.title" || $body === "{$base}.body") {
            return ['Update', 'You have a new update. Log in to the app for more details.'];
        }

        return [$title, $body];
    }

    /**
     * Creates the in-app row and sends the push. Returns true when FCM
     * accepted at least one device. Never throws.
     */
    public static function send(
        User $user,
        string $kind,
        string $decision,
        array $data = [],
        array $replace = [],
        ?FcmService $fcm = null
    ): bool {
        try {
            [$title, $body] = self::message(
                $kind,
                $decision,
                $user->locale === 'sw' ? 'sw' : 'en',
                $replace
            );

            $notification = Notification::create([
                'user_id' => $user->id,
                'title'   => $title,
                'body'    => $body,
                'type'    => self::type($kind, $decision),
                'data'    => $data,
                'is_read' => false,
            ]);

            // PushRouting calls hasRole(); badge is computed AFTER the row exists.
            $user->loadMissing('roles');
            $notification->setRelation('user', $user);

            $pushed = ($fcm ?? app(FcmService::class))->sendFromNotification($notification);

            Log::info('Fundi decision push processed', [
                'user_id'  => $user->id,
                'kind'     => $kind,
                'decision' => $decision,
                'pushed'   => $pushed,
            ]);

            return (bool) $pushed;
        } catch (Throwable $e) {
            Log::warning('Fundi decision push failed', [
                'user_id'  => $user->id ?? null,
                'kind'     => $kind,
                'decision' => $decision,
                'error'    => $e->getMessage(),
            ]);

            return false;
        }
    }

    // ───────────── Controller entry points (run AFTER the response) ─────────────

    public static function dispatchLocation(int $changeId): void
    {
        self::later(fn () => self::sendForLocation($changeId));
    }

    public static function dispatchService(int $changeId): void
    {
        self::later(fn () => self::sendForService($changeId));
    }

    /** $received = true: pop-up for a request that is still pending. */
    public static function sendForLocation(int $changeId, bool $received = false): bool
    {
        try {
            $change = TechnicianLocationChangeRequest::with('technician.user.roles')->find($changeId);
            $user   = $change?->technician?->user;

            $decision = $received ? self::RECEIVED : (string) $change?->status;
            $allowed  = $received ? ['pending'] : [self::APPROVED, self::REJECTED];

            if (!$user || !in_array($change->status, $allowed, true)) {
                return false;
            }

            return self::send(
                $user,
                self::KIND_LOCATION,
                $decision,
                [
                    'change_id'     => $change->id,
                    'technician_id' => $change->technician_id,
                    'status'        => $change->status,
                    'area'          => $change->new_area,
                    'latitude'      => $change->new_latitude,
                    'longitude'     => $change->new_longitude,
                ],
                ['area' => trim((string) $change->new_area) ?: '-']
            );
        } catch (Throwable $e) {
            Log::warning('Location decision push failed', ['change_id' => $changeId, 'error' => $e->getMessage()]);
            return false;
        }
    }

    public static function sendForService(int $changeId, bool $received = false): bool
    {
        try {
            $change = TechnicianServiceChangeRequest::with('technician.user.roles')->find($changeId);
            $user   = $change?->technician?->user;

            $decision = $received ? self::RECEIVED : (string) $change?->status;
            $allowed  = $received ? ['pending'] : [self::APPROVED, self::REJECTED];

            if (!$user || !in_array($change->status, $allowed, true)) {
                return false;
            }

            return self::send(
                $user,
                self::KIND_SERVICE,
                $decision,
                [
                    'change_id'           => $change->id,
                    'technician_id'       => $change->technician_id,
                    'status'              => $change->status,
                    'added_service_ids'   => $change->added_service_ids ?? [],
                    'removed_service_ids' => $change->removed_service_ids ?? [],
                ]
            );
        } catch (Throwable $e) {
            Log::warning('Service decision push failed', ['change_id' => $changeId, 'error' => $e->getMessage()]);
            return false;
        }
    }

    private static function later(\Closure $job): void
    {
        try {
            dispatch($job)->afterResponse();
        } catch (Throwable $e) {
            Log::warning('Fundi decision push dispatch failed', ['error' => $e->getMessage()]);
        }
    }
}