<?php
// app/Services/JobReassignmentMailer.php

namespace App\Services;

use App\Mail\JobReassignedMail;
use App\Models\JobReassignment;
use App\Models\User;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;

class JobReassignmentMailer
{
    /** Emails the new fundi, the old fundi and the customer, each in their language. Never throws. */
    public function send(JobReassignment $r): void
    {
        $r->loadMissing(['job.customer', 'job.request.service', 'fromTechnician.user', 'toTechnician.user']);

        $this->deliver($r, 'new', $r->toTechnician?->user);
        $this->deliver($r, 'old', $r->fromTechnician?->user);
        $this->deliver($r, 'customer', $r->job?->customer);
    }

    private function deliver(JobReassignment $r, string $type, ?User $to): void
    {
        if (!$to || !$to->email) {
            return; // some users have no email
        }

        try {
            // Only the new fundi receives the files.
            $files = $type === 'new' ? ($r->attachments ?? []) : [];

            Mail::to($to->email)->send(new JobReassignedMail($this->data($r, $type, $to), $files));
        } catch (\Throwable $e) {
            Log::error('Reassignment email failed', [
                'reassignment_id' => $r->id,
                'type'            => $type,
                'user_id'         => $to->id,
                'error'           => $e->getMessage(),
            ]);
        }
    }

    private function data(JobReassignment $r, string $type, User $to): array
    {
        $sw  = $to->locale === 'sw';
        $say = fn (string $swahili, string $english) => $sw ? $swahili : $english;

        $job      = $r->job;
        $service  = $job?->request?->service;
        $old      = $r->fromTechnician?->user;
        $new      = $r->toTechnician?->user;
        $customer = $job?->customer;

        $rows = [
            $say('Namba ya kazi', 'Job number') => $job?->job_number,
            $say('Huduma', 'Service')           => $service?->getNameForLocale($sw ? 'sw' : 'en'),
            $say('Hali', 'Status')              => $r->job_status === 'on-progress'
                ? $say('Inaendelea', 'On progress') : $r->job_status,
            $say('Kutoka kwa', 'From')          => $old?->name,
            $say('Kwenda kwa', 'To')            => $new?->name,
            $say('Tarehe', 'Date')              => $r->created_at?->copy()
                ->timezone('Africa/Dar_es_Salaam')->format('d M Y H:i'),
        ];

        [$title, $intro] = match ($type) {
            'new' => [
                $say('Umepewa kazi mpya', 'A job has been assigned to you'),
                $say('Msimamizi amekuhamishia kazi hii.', 'The administrator has moved this job to you.'),
            ],
            'old' => [
                $say('Kazi imehamishwa', 'Job moved'),
                $say('Kazi hii imehamishiwa fundi mwingine.', 'This job has been moved to another technician.'),
            ],
            default => [
                $say('Fundi wako amebadilishwa', 'Your technician has changed'),
                $say('Kazi yako sasa inashughulikiwa na fundi mwingine.', 'Another technician is now handling your job.'),
            ],
        };

        if ($type === 'new') {
            $rows[$say('Mteja', 'Customer')]               = $customer?->name;
            $rows[$say('Simu ya mteja', 'Customer phone')] = $customer?->phone;
            $rows[$say('Tatizo', 'Problem')]               = $job?->request?->description;
        } elseif ($type === 'customer') {
            $rows[$say('Simu ya fundi mpya', 'New technician phone')] = $new?->phone;
        }

        return [
            'locale'           => $sw ? 'sw' : 'en',
            'section'          => $say('Uhamisho wa kazi', 'Job reassignment'),
            'title'            => $title,
            'greeting'         => $say('Habari ', 'Hello ') . $to->name . ',',
            'intro'            => $intro,
            'rows'             => $rows,
            'notesLabel'       => $say('Maelezo ya msimamizi', 'Administrator notes'),
            'notes'            => $type === 'new' ? $r->description : null,
            'attachmentsLabel' => $say('Viambatisho', 'Attachments'),
            'attachments'      => $type === 'new' ? array_column($r->attachments ?? [], 'name') : [],
            'footer'           => $say(
                'Ujumbe huu umetumwa na mfumo wa Nearby Fundi.',
                'This message was sent by the Nearby Fundi system.'
            ),
        ];
    }
}
