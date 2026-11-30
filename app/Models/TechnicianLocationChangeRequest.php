<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class TechnicianLocationChangeRequest extends Model
{
    public const PENDING  = 'pending';
    public const APPROVED = 'approved';
    public const REJECTED = 'rejected';

    protected $table = 'technician_location_change_requests';

    protected $fillable = [
        'technician_id',
        'old_area', 'old_latitude', 'old_longitude',
        'new_area', 'new_latitude', 'new_longitude',
        'reason', 'status', 'rejection_reason',
        'reviewed_by', 'reviewed_at',
        'unblocked_by', 'unblocked_at',
        'admin_notified_at',
    ];

    protected $hidden = ['pending_technician_id'];

    protected $casts = [
        'old_latitude'      => 'float',
        'old_longitude'     => 'float',
        'new_latitude'      => 'float',
        'new_longitude'     => 'float',
        'reviewed_at'       => 'datetime',
        'unblocked_at'      => 'datetime',
        'admin_notified_at' => 'datetime',
    ];

    public function technician()
    {
        return $this->belongsTo(Technician::class);
    }

    public function reviewer()
    {
        return $this->belongsTo(User::class, 'reviewed_by');
    }

    public function isPending(): bool
    {
        return $this->status === self::PENDING;
    }

    /** Rejected places this Fundi may not use (until an admin unblocks). */
    public function scopeBlockedFor($query, int $technicianId)
    {
        return $query->where('technician_id', $technicianId)
            ->where('status', self::REJECTED)
            ->whereNull('unblocked_at');
    }

    /** OpenStreetMap link with a marker. */
    public static function mapUrl(?float $lat, ?float $lng): ?string
    {
        if ($lat === null || $lng === null) {
            return null;
        }

        return "https://www.openstreetmap.org/?mlat={$lat}&mlon={$lng}#map=16/{$lat}/{$lng}";
    }

    /** Rough box around Tanzania (same limits as the app's map). */
    public static function insideTanzania(float $lat, float $lng): bool
    {
        return $lat >= -12.0 && $lat <= -0.8 && $lng >= 29.0 && $lng <= 40.9;
    }

    /** Distance in metres between two points (haversine). */
    public static function distanceMeters(float $lat1, float $lng1, float $lat2, float $lng2): float
    {
        $dLat = deg2rad($lat2 - $lat1);
        $dLng = deg2rad($lng2 - $lng1);

        $a = sin($dLat / 2) ** 2
            + cos(deg2rad($lat1)) * cos(deg2rad($lat2)) * sin($dLng / 2) ** 2;

        return 6371000 * 2 * asin(min(1.0, sqrt($a)));
    }

    public static function isBlocked(int $technicianId, float $lat, float $lng): bool
    {
        $radius = (float) config('services.location_change.block_radius_m', 500);

        return self::blockedFor($technicianId)->get()->contains(
            fn (self $r) => self::distanceMeters($lat, $lng, $r->new_latitude, $r->new_longitude) <= $radius
        );
    }
}
