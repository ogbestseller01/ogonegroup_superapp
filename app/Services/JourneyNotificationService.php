<?php

namespace App\Services;

use App\Mail\JourneyMail;
use App\Models\JobJourney;
use App\Models\Notification;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;
use Throwable;

/**
 * Journey messages to the CUSTOMER. Runs AFTER the HTTP response and never
 * breaks the request.
 *   started   → push (pop-up) + in-app + email
 *   arrived   → push (pop-up) + in-app + email
 *   cancelled → push + in-app
 */
class JourneyNotificationService
{
    private const TEXT = [
        'en' => [
            'started_title'   => 'Your fundi is on the way',
            'started_body'    => ':fundi has left for job :job. You can follow the journey in the app.',
            'started_badge'   => 'On the way',
            'started_time'    => 'Start time',
            'arrived_title'   => 'Your fundi has arrived',
            'arrived_body'    => ':fundi has arrived at your location for job :job.',
            'cancelled_title' => 'The fundi stopped the journey',
            'cancelled_body'  => ':fundi stopped the journey for job :job. Please contact them.',
            'greeting'        => 'Hello :name,',
            'badge'           => 'Arrived',
            'fundi'           => 'Fundi',
            'job'             => 'Job',
            'time'            => 'Arrival time',
            'footer'          => 'This is an automatic message from Nearby Fundi.',
        ],
        'sw' => [
            'started_title'   => 'Fundi wako yuko njiani',
            'started_body'    => ':fundi ameondoka kwa kazi :job. Unaweza kufuatilia safari ndani ya programu.',
            'started_badge'   => 'Yuko njiani',
            'started_time'    => 'Muda wa kuondoka',
            'arrived_title'   => 'Fundi wako amefika',
            'arrived_body'    => ':fundi amefika ulipo kwa kazi :job.',
            'cancelled_title' => 'Fundi amesitisha safari',
            'cancelled_body'  => ':fundi amesitisha safari ya kazi :job. Tafadhali wasiliana naye.',
            'greeting'        => 'Habari :name,',
            'badge'           => 'Amefika',
            'fundi'           => 'Fundi',
            'job'             => 'Kazi',
            'time'            => 'Muda wa kufika',
            'footer'          => 'Huu ni ujumbe wa moja kwa moja kutoka Nearby Fundi.',
        ],
    ];

    public static function dispatchStarted(int $id): void   { self::later(fn () => app(self::class)->send($id, 'started')); }
    public static function dispatchArrived(int $id): void   { self::later(fn () => app(self::class)->send($id, 'arrived')); }
    public static function dispatchCancelled(int $id): void { self::later(fn () => app(self::class)->send($id, 'cancelled')); }

    private static function later(\Closure $job): void
    {
        try {
            dispatch($job)->afterResponse();
        } catch (Throwable $e) {
            Log::warning('Journey notification dispatch failed', ['error' => $e->getMessage()]);
        }
    }

    public function send(int $journeyId, string $event): void
    {
        try {
            $journey  = JobJourney::with(['job', 'technician.user', 'customer'])->find($journeyId);
            $customer = $journey?->customer;
            if (!$customer) return;

            $locale = $customer->locale === 'sw' ? 'sw' : 'en';
            $t      = self::TEXT[$locale];
            $swap   = [
                ':fundi' => (string) ($journey->technician?->user?->name ?? 'Fundi'),
                ':job'   => (string) ($journey->job?->job_number ?? ''),
                ':name'  => (string) $customer->name,
            ];

            $title = strtr($t["{$event}_title"], $swap);
            $body  = strtr($t["{$event}_body"], $swap);
            $type  = "job_fundi_{$event}";            // contains "job" → opens the Jobs tab
            $data  = ['job_id' => $journey->job_id, 'journey_id' => $journey->id, 'event' => $type];

            // 1) In-app notification (adjust columns if your table differs)
            try {
                Notification::create([
                    'user_id' => $customer->id,
                    'title'   => $title,
                    'body'    => $body,
                    'type'    => $type,
                    'data'    => $data,
                    'is_read' => false,
                ]);
            } catch (Throwable $e) {
                Log::warning('Journey in-app notification failed', ['error' => $e->getMessage()]);
            }

            // 2) Pop-up push (never throws)
            try {
                app(PushGateway::class)->toUser($customer, $title, $body, $type, $data);
            } catch (Throwable $e) {
                Log::warning('Journey push failed', ['error' => $e->getMessage()]);
            }

            // 3) Email when the fundi starts and when the fundi arrives
            if (in_array($event, ['started', 'arrived'], true) && !empty($customer->email)) {
                $at   = $event === 'started' ? $journey->started_at : $journey->arrived_at;
                $time = $at?->copy()->timezone('Africa/Dar_es_Salaam')->format('d/m/Y H:i') . ' (EAT)';

                Mail::to($customer->email)->send(new JourneyMail($title, [
                    'locale'   => $locale,
                    'badge'    => $event === 'started' ? $t['started_badge'] : $t['badge'],
                    'title'    => $title,
                    'greeting' => strtr($t['greeting'], $swap),
                    'intro'    => $body,
                    'rows'     => [
                        $t['fundi'] => $swap[':fundi'],
                        $t['job']   => $swap[':job'],
                        ($event === 'started' ? $t['started_time'] : $t['time']) => $time,
                    ],
                    'footer'   => $t['footer'],
                ]));
            }
        } catch (Throwable $e) {
            Log::warning('Journey notification failed', ['journey_id' => $journeyId, 'error' => $e->getMessage()]);
        }
    }
}