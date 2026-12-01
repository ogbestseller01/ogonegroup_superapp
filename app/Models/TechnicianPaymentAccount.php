<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * Where a FUNDI gets paid. Optional, one per technician.
 * While registering the row belongs to a draft; step 6 moves it
 * to the new technician.
 */
class TechnicianPaymentAccount extends Model
{
    public const TYPE_BANK   = 'bank';
    public const TYPE_LIPA   = 'lipa';
    public const TYPE_MOBILE = 'mobile';

    public const TYPES = [self::TYPE_BANK, self::TYPE_LIPA, self::TYPE_MOBILE];

    protected $table = 'technician_payment_accounts';

    protected $fillable = [
        'technician_id',
        'registration_draft_id',
        'account_type',
        'provider_name',
        'account_number',
        'account_name',
    ];

    protected $hidden = [
        'technician_id',
        'registration_draft_id',
    ];

    protected function casts(): array
    {
        return [
            // Encrypted at rest with APP_KEY.
            'account_number' => 'encrypted',
        ];
    }

    public function technician(): BelongsTo
    {
        return $this->belongsTo(Technician::class);
    }

    /** Step 6: move the draft's account (if any) to the new technician. */
    public static function attachDraftToTechnician(int $draftId, int $technicianId): bool
    {
        return static::query()
            ->where('registration_draft_id', $draftId)
            ->whereNull('technician_id')
            ->update([
                'technician_id'         => $technicianId,
                'registration_draft_id' => null,
            ]) > 0;
    }
}
