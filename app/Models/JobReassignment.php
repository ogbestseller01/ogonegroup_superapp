<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class JobReassignment extends Model
{
    protected $fillable = [
        'job_id', 'request_id', 'from_technician_id', 'to_technician_id',
        'reassigned_by', 'description', 'attachments', 'job_status',
    ];

    protected $casts = ['attachments' => 'array'];

    public function job(): BelongsTo
    {
        return $this->belongsTo(Job::class, 'job_id');
    }

    // withTrashed: history must still show names of deleted accounts.
    public function fromTechnician(): BelongsTo
    {
        return $this->belongsTo(Technician::class, 'from_technician_id')->withTrashed();
    }

    public function toTechnician(): BelongsTo
    {
        return $this->belongsTo(Technician::class, 'to_technician_id')->withTrashed();
    }

    public function admin(): BelongsTo
    {
        return $this->belongsTo(User::class, 'reassigned_by')->withTrashed();
    }
}
