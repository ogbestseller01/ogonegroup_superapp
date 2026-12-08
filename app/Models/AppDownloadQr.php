<?php

namespace App\Models;

use Carbon\Carbon;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Str;

class AppDownloadQr extends Model
{
    public const VALIDITIES = ['day', 'week', 'month', 'quarter', 'half_year', 'year', 'never'];

    protected $fillable = [
        'label', 'token', 'ios_url', 'android_url', 'validity', 'expires_at',
        'is_active', 'created_by',
    ];

    protected $casts = [
        'is_active'       => 'boolean',
        'scans_count'     => 'integer',
        'ios_clicks'      => 'integer',
        'android_clicks'  => 'integer',
        'expires_at'      => 'datetime',
        'last_scanned_at' => 'datetime',
    ];

    /** Expiry counted from now. null = never expires. */
    public static function expiryFor(string $validity): ?Carbon
    {
        return match ($validity) {
            'day'       => now()->addDay(),
            'week'      => now()->addWeek(),
            'month'     => now()->addMonthNoOverflow(),
            'quarter'   => now()->addMonthsNoOverflow(3),
            'half_year' => now()->addMonthsNoOverflow(6),
            'year'      => now()->addYearNoOverflow(),
            default     => null,
        };
    }

    public static function newToken(): string
    {
        do {
            $token = Str::random(12);
        } while (static::where('token', $token)->exists());

        return $token;
    }

    public function getIsExpiredAttribute(): bool
    {
        return $this->expires_at !== null && $this->expires_at->isPast();
    }

    public function getStatusAttribute(): string
    {
        if (!$this->is_active) return 'revoked';
        if ($this->is_expired) return 'expired';
        return 'active';
    }

    /** The link encoded inside the QR. Uses APP_URL so it never changes. */
    public function getQrPayloadAttribute(): string
    {
        return rtrim(config('app.url'), '/') . "/api/v28/d/{$this->token}";
    }

    public function scopeValid($q)
    {
        return $q->where('is_active', true)
            ->where(fn ($w) => $w->whereNull('expires_at')->orWhere('expires_at', '>', now()));
    }

    public function scopeExpired($q)
    {
        return $q->where('is_active', true)
            ->whereNotNull('expires_at')
            ->where('expires_at', '<=', now());
    }

    public function scopeRevoked($q)
    {
        return $q->where('is_active', false);
    }
}