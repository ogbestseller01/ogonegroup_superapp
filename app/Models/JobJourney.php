<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class JobJourney extends Model
{
    public const ON_THE_WAY = 'on_the_way';
    public const ARRIVED    = 'arrived';
    public const CANCELLED  = 'cancelled';

    /** The fundi counts as arrived inside this radius (GPS in cities drifts). */
    public const ARRIVAL_RADIUS_M = 75;

    protected $fillable = [
        'job_id', 'technician_id', 'customer_id', 'status',
        'start_latitude', 'start_longitude',
        'dest_latitude', 'dest_longitude',
        'last_latitude', 'last_longitude', 'last_located_at', 'distance_m',
        'cancel_reason', 'started_at', 'arrived_at', 'cancelled_at',
    ];

    protected $casts = [
        'start_latitude'  => 'float',
        'start_longitude' => 'float',
        'dest_latitude'   => 'float',
        'dest_longitude'  => 'float',
        'last_latitude'   => 'float',
        'last_longitude'  => 'float',
        'distance_m'      => 'integer',
        'last_located_at' => 'datetime',
        'started_at'      => 'datetime',
        'arrived_at'      => 'datetime',
        'cancelled_at'    => 'datetime',
    ];

    public function job(): BelongsTo        { return $this->belongsTo(Job::class); }
    public function technician(): BelongsTo { return $this->belongsTo(Technician::class); }
    public function customer(): BelongsTo   { return $this->belongsTo(User::class, 'customer_id'); }

    public function isActive(): bool { return $this->status === self::ON_THE_WAY; }

    /** Great-circle distance in metres. */
    public static function distanceMeters(float $lat1, float $lng1, float $lat2, float $lng2): float
    {
        $r    = 6371000;
        $dLat = deg2rad($lat2 - $lat1);
        $dLng = deg2rad($lng2 - $lng1);
        $a    = sin($dLat / 2) ** 2
              + cos(deg2rad($lat1)) * cos(deg2rad($lat2)) * sin($dLng / 2) ** 2;

        return $r * 2 * atan2(sqrt($a), sqrt(1 - $a));
    }
}