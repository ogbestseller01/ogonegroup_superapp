<?php
// app/Mail/JobReassignedMail.php

namespace App\Mail;

use Illuminate\Bus\Queueable;
use Illuminate\Mail\Mailable;
use Illuminate\Queue\SerializesModels;
use Illuminate\Support\Facades\Storage;

class JobReassignedMail extends Mailable
{
    use Queueable, SerializesModels;

    /**
     * @param array $m     Texts and rows for the view.
     * @param array $files [['name' => ..., 'path' => ...]] on the private "local" disk.
     */
    public function __construct(public array $m, public array $files = [])
    {
    }

    public function build()
    {
        $this->subject($this->m['title'] . ' - Nearby Fundi')
             ->view('emails.job-reassigned')
             ->with(['m' => $this->m]);

        foreach ($this->files as $file) {
            $this->attach(Storage::disk('local')->path($file['path']), ['as' => $file['name']]);
        }

        return $this;
    }
}
