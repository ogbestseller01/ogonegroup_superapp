<?php

namespace App\Services;

use App\Mail\LocationChangeMail;
use App\Models\TechnicianLocationChangeRequest as ChangeRequest;
use App\Models\User;
use App\Support\FundiDecisionPush;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;
use Throwable;

/**
 * Emails for location changes. Runs AFTER the HTTP response and never
 * breaks the request.
 *
 *  submitted → admins get an email; the fundi gets "received" (email + pop-up)
 *  approved / rejected → the fundi gets an email (the pop-up is sent separately)
 */
class LocationChangeNotificationService
{
    private const TZ = 'Africa/Dar_es_Salaam';

    /** Recipients are everyone holding this permission (directly or by role). */
    private const APPROVER_PERMISSION = 'location-changes.approve';

    private const TEXT = [
        'en' => [
            'submitted_subject' => 'Location change awaiting approval: :name',
            'submitted_title'   => 'New location change request',
            'submitted_intro'   => ':name has asked to change their location. Please review the request.',
            'received_subject'  => 'We received your location change request',
            'received_title'    => 'Location change request received',
            'received_intro'    => 'Your request is waiting for admin approval. We will tell you as soon as it is reviewed.',
            'approved_subject'  => 'Your location change was approved',
            'approved_title'    => 'Location change approved',
            'approved_intro'    => 'Your profile now shows your new location.',
            'rejected_subject'  => 'Your location change was rejected',
            'rejected_title'    => 'Location change rejected',
            'rejected_intro'    => 'Your location was not changed. The requested location is now blocked for your account.',
            'badge_submitted'   => 'Pending',
            'badge_received'    => 'Received',
            'badge_approved'    => 'Approved',
            'badge_rejected'    => 'Rejected',
            'greeting'          => 'Hello :name,',
            'request'           => 'Request',
            'fundi'             => 'Fundi',
            'phone'             => 'Phone',
            'date'              => 'Submitted',
            'old'               => 'Current location',
            'previous'          => 'Previous location',
            'new'               => 'Requested location',
            'map'               => 'Open in map',
            'none'              => 'Not set',
            'reason'            => 'Reason from Fundi',
            'rejection'         => 'Reason for rejection',
            'button'            => 'Review request',
            'footer'            => 'This is an automatic message from Nearby Fundi.',
        ],
        'sw' => [
            'submitted_subject' => 'Ombi la kubadili eneo linasubiri idhini: :name',
            'submitted_title'   => 'Ombi jipya la kubadili eneo',
            'submitted_intro'   => ':name ameomba kubadili eneo lake. Tafadhali lipitie ombi hili.',
            'received_subject'  => 'Tumepokea ombi lako la kubadili eneo',
            'received_title'    => 'Ombi la kubadili eneo limepokelewa',
            'received_intro'    => 'Ombi lako linasubiri idhini ya msimamizi. Tutakujulisha likishapitiwa.',
            'approved_subject'  => 'Ombi lako la kubadili eneo limeidhinishwa',
            'approved_title'    => 'Eneo jipya limeidhinishwa',
            'approved_intro'    => 'Wasifu wako sasa unaonyesha eneo lako jipya.',
            'rejected_subject'  => 'Ombi lako la kubadili eneo limekataliwa',
            'rejected_title'    => 'Mabadiliko ya eneo yamekataliwa',
            'rejected_intro'    => 'Eneo lako halijabadilishwa. Eneo uliloomba sasa limezuiwa kwenye akaunti yako.',
            'badge_submitted'   => 'Inasubiri',
            'badge_received'    => 'Limepokelewa',
            'badge_approved'    => 'Limeidhinishwa',
            'badge_rejected'    => 'Limekataliwa',
            'greeting'          => 'Habari :name,',
            'request'           => 'Ombi',
            'fundi'             => 'Fundi',
            'phone'             => 'Simu',
            'date'              => 'Lilitumwa',
            'old'               => 'Eneo la sasa',
            'previous'          => 'Eneo la awali',
            'new'               => 'Eneo lililoombwa',
            'map'               => 'Fungua kwenye ramani',
            'none'              => 'Halijawekwa',
            'reason'            => 'Sababu ya Fundi',
            'rejection'         => 'Sababu ya kukataliwa',
            'button'            => 'Pitia ombi',
            'footer'            => 'Huu ni ujumbe wa moja kwa moja kutoka Nearby Fundi.',
        ],
    ];

    /** Controller calls this once per new request: admins + fundi are both told. */
    public static function dispatchSubmitted(int $changeId): void
    {
        self::later(fn () => app(self::class)->notifyApprovers($changeId));
        self::later(fn () => app(self::class)->notifyFundiReceived($changeId));
    }

    public static function dispatchDecision(int $changeId): void
    {
        self::later(fn () => app(self::class)->notifyFundi($changeId));
    }

    private static function later(\Closure $job): void
    {
        try {
            dispatch($job)->afterResponse();
        } catch (Throwable $e) {
            Log::warning('Location change notification dispatch failed', ['error' => $e->getMessage()]);
        }
    }

    public function notifyApprovers(int $changeId): void
    {
        try {
            $change = ChangeRequest::with('technician.user')->find($changeId);
            if (!$change || !$change->technician?->user) {
                return;
            }

            $approvers = User::permission(self::APPROVER_PERMISSION)
                ->where('is_active', true)
                ->whereNotNull('email')
                ->get();

            if ($approvers->isEmpty()) {
                Log::warning('No approver with an email for location changes', ['change_id' => $changeId]);
                return;
            }

            $sent = 0;

            foreach ($approvers as $admin) {
                // One failed address must not stop the others.
                try {
                    Mail::to($admin->email)->send($this->buildMail($change, $admin, 'submitted'));
                    $sent++;
                } catch (Throwable $e) {
                    Log::warning('Location change admin email failed', [
                        'change_id' => $changeId,
                        'admin_id'  => $admin->id,
                        'error'     => $e->getMessage(),
                    ]);
                }
            }

            if ($sent > 0) {
                $change->update(['admin_notified_at' => now()]);
            }
        } catch (Throwable $e) {
            Log::warning('Location change admin notification failed', [
                'change_id' => $changeId,
                'error'     => $e->getMessage(),
            ]);
        }
    }

    /** "We received your request": pop-up first (works without email), then email. */
    public function notifyFundiReceived(int $changeId): void
    {
        try {
            $change = ChangeRequest::with('technician.user')->find($changeId);
            $user   = $change?->technician?->user;

            if (!$user || !$change->isPending()) {
                return;
            }

            FundiDecisionPush::sendForLocation($changeId, true);

            if (!empty($user->email)) {
                Mail::to($user->email)->send($this->buildMail($change, $user, 'received'));
            }
        } catch (Throwable $e) {
            Log::warning('Location change received notification failed', [
                'change_id' => $changeId,
                'error'     => $e->getMessage(),
            ]);
        }
    }

    public function notifyFundi(int $changeId): void
    {
        try {
            $change = ChangeRequest::with('technician.user')->find($changeId);
            $user   = $change?->technician?->user;

            if (!$user || empty($user->email) || $change->isPending()) {
                return;
            }

            Mail::to($user->email)->send($this->buildMail($change, $user, $change->status));
        } catch (Throwable $e) {
            Log::warning('Location change decision email failed', [
                'change_id' => $changeId,
                'error'     => $e->getMessage(),
            ]);
        }
    }

    /** $type: submitted | received | approved | rejected */
    private function buildMail(ChangeRequest $change, User $recipient, string $type): LocationChangeMail
    {
        $locale = $recipient->locale === 'sw' ? 'sw' : 'en';
        $t      = self::TEXT[$locale];
        $fundi  = $change->technician->user;
        $swap   = [':name' => (string) $fundi->name];

        $rows = [$t['request'] => '#' . $change->id];

        if ($type === 'submitted') {
            $rows[$t['fundi']] = $fundi->name;
            $rows[$t['phone']] = $fundi->phone ?: '-';
        }

        $rows[$t['date']] = $change->created_at
            ?->copy()->timezone(self::TZ)->format('d/m/Y H:i') . ' (EAT)';

        $adminUrl = (string) config('services.admin_panel.url', '');

        return new LocationChangeMail(strtr($t["{$type}_subject"], $swap), [
            'locale'          => $locale,
            'type'            => $type,
            'badge'           => $t["badge_{$type}"],
            'title'           => $t["{$type}_title"],
            'greeting'        => strtr($t['greeting'], [':name' => (string) $recipient->name]),
            'intro'           => strtr($t["{$type}_intro"], $swap),
            'rows'            => $rows,
            'locations'       => [
                [
                    'label' => $type === 'approved' ? $t['previous'] : $t['old'],
                    'area'  => $change->old_area ?: $t['none'],
                    'url'   => ChangeRequest::mapUrl($change->old_latitude, $change->old_longitude),
                ],
                [
                    'label' => $t['new'],
                    'area'  => $change->new_area,
                    'url'   => ChangeRequest::mapUrl($change->new_latitude, $change->new_longitude),
                ],
            ],
            'mapText'         => $t['map'],
            'reasonLabel'     => $t['reason'],
            'reason'          => $change->reason,
            'rejectionLabel'  => $t['rejection'],
            'rejectionReason' => $change->rejection_reason,
            'buttonText'      => $t['button'],
            'buttonUrl'       => $type === 'submitted' && $adminUrl !== '' ? $adminUrl : null,
            'footer'          => $t['footer'],
        ]);
    }
}