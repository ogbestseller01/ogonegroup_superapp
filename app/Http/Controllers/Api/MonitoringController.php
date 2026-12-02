<?php
// app/Http/Controllers/Api/MonitoringController.php

declare(strict_types=1);

namespace App\Http\Controllers\Api;

use App\Models\RequestLog;
use App\Models\ServiceRequest;
use App\Models\Technician;
use Carbon\Carbon;
use Carbon\CarbonInterface;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Validator;

class MonitoringController extends BaseApiController
{
    private const TIMEOUT_MINUTES  = 5;
    private const PENDING_DAYS_BACK = 3;
    private const TIMEZONE          = 'Africa/Dar_es_Salaam';
    private const AVG_SPEED_KMH     = 30;

    /** Every status the app understands. */
    private const ALL_STATUSES = [
        'pending', 'accepted', 'on_the_way', 'arrived',
        'in_progress', 'completed', 'rejected', 'cancelled',
    ];

    /** Default statuses returned by the live map. */
    private const DEFAULT_MAP_STATUSES = [
        'pending', 'accepted', 'on_the_way', 'arrived', 'completed',
    ];

    /** Whitelisted sort columns for getTechnicians(). */
    private const SORTABLE = [
        'created_at', 'updated_at', 'rating', 'experience', 'hourly_rate', 'area',
    ];

    // ──────────────────────────────────────────────────────────
    // Small helpers
    // ──────────────────────────────────────────────────────────

    private function now(): Carbon
    {
        return Carbon::now(self::TIMEZONE);
    }

    private function today(): string
    {
        return $this->now()->toDateString();
    }

    /**
     * Turn ANY date-like value (Carbon, string, null) into an ISO-8601 string.
     * THIS is what fixes your production crash on line 114.
     */
    private function iso(mixed $value): ?string
    {
        if ($value === null || $value === '') {
            return null;
        }

        if ($value instanceof CarbonInterface) {
            return $value->toIso8601String();
        }

        try {
            return Carbon::parse((string) $value)->toIso8601String();
        } catch (\Throwable) {
            return null;
        }
    }

    private function formatTanzaniaPhone(string $phone): string
    {
        $clean = preg_replace('/\D+/', '', $phone) ?? '';

        if (str_starts_with($clean, '255')) {
            return $clean;
        }
        if (strlen($clean) === 10 && $clean[0] === '0') {
            return '255' . substr($clean, 1);
        }
        if (strlen($clean) === 9) {
            return '255' . $clean;
        }

        return $clean;
    }

    private function checkMonitoringRole(Request $request): void
    {
        $user = $request->user();
        abort_unless($user, 401, 'Not authenticated.');
        abort_unless(
            $user->hasAnyRole(['ADMINISTRATOR', 'MONITORING_OFFICER']),
            403,
            'Admin or Monitoring Officer access required.'
        );
    }

    private function logRequestAction(
        int $requestId,
        int $userId,
        string $action,
        ?string $oldStatus,
        string $newStatus,
        ?string $notes = null,
        ?string $ip = null
    ): void {
        RequestLog::create([
            'request_id' => $requestId,
            'user_id'    => $userId,
            'action'     => $action,
            'old_status' => $oldStatus,
            'new_status' => $newStatus,
            'notes'      => $notes,
            'ip_address' => $ip ?? request()->ip(),
        ]);
    }

    private function haversineDistance(float $lat1, float $lon1, float $lat2, float $lon2): float
    {
        $earthRadiusKm = 6371;
        $dLat = deg2rad($lat2 - $lat1);
        $dLon = deg2rad($lon2 - $lon1);

        $a = sin($dLat / 2) ** 2
           + cos(deg2rad($lat1)) * cos(deg2rad($lat2)) * sin($dLon / 2) ** 2;

        return $earthRadiusKm * 2 * atan2(sqrt($a), sqrt(1 - $a));
    }

    // ──────────────────────────────────────────────────────────
    // Formatters
    // ──────────────────────────────────────────────────────────

    private function formatTechnicianDetails(?Technician $technician, bool $detailed = false): ?array
    {
        if (!$technician) {
            return null;
        }

        $user = $technician->user;

        $data = [
            'id'            => $technician->id,
            'name'          => $user->name ?? 'Unknown',
            'phone'         => $user->phone ?? '',
            'email'         => $user->email ?? '',
            'profile_photo' => $technician->profile_photo
                ? url('storage/' . ltrim($technician->profile_photo, '/'))
                : null,
            'area'          => $technician->area,
            'latitude'      => $technician->latitude !== null ? (float) $technician->latitude : null,
            'longitude'     => $technician->longitude !== null ? (float) $technician->longitude : null,
            'is_online'     => (bool) $technician->is_online,
            'rating'        => (float) ($technician->rating ?? 0),
            'verified'      => (bool) $technician->verified,
            'experience'    => (int) ($technician->experience ?? 0),
            'hourly_rate'   => $technician->hourly_rate !== null ? (float) $technician->hourly_rate : null,
            'services'      => $technician->relationLoaded('services')
                ? $technician->services->pluck('name')->all()
                : $technician->services()->pluck('name')->all(),
            'last_activity' => $this->iso($technician->last_activity_at),
        ];

        if ($detailed) {
            $data['stats']      = $this->technicianStats($technician->id);
            $data['bio']        = $technician->bio;
            $data['created_at'] = $this->iso($technician->created_at);
        }

        return $data;
    }

    /**
     * One query instead of eight, and works with a technician_id that has
     * no requests at all.
     *
     * @return array<string,int>
     */
    private function technicianStats(int $technicianId): array
    {
        $rows = ServiceRequest::query()
            ->where('technician_id', $technicianId)
            ->selectRaw('status, COUNT(*) as total')
            ->groupBy('status')
            ->pluck('total', 'status');

        $stats = ['total' => 0];
        foreach (self::ALL_STATUSES as $status) {
            $stats[$status] = (int) ($rows[$status] ?? 0);
            $stats['total'] += $stats[$status];
        }

        return $stats;
    }

    private function formatMapRequest(ServiceRequest $request, Carbon $timeoutThreshold, Carbon $now): array
    {
        $isTimeout = $request->status === 'pending' && $request->created_at !== null
            && $request->created_at <= $timeoutThreshold;

        $latitude  = $request->latitude  ?? optional($request->technician)->latitude;
        $longitude = $request->longitude ?? optional($request->technician)->longitude;

        $logs = $request->relationLoaded('logs') ? $request->logs : collect();

        return [
            'id'              => $request->id,
            'description'     => $request->description,
            'status'          => $request->status,
            'is_timeout'      => $isTimeout,
            'minutes_elapsed' => $request->status === 'pending' && $request->created_at
                ? (int) round($request->created_at->diffInMinutes($now))
                : null,
            'created_at'      => $this->iso($request->created_at),
            'date'            => optional($request->created_at)->toDateString(),
            'day_ago'         => $request->created_at
                ? (int) $request->created_at->diffInDays($now)
                : null,
            'latitude'        => $latitude  !== null ? (float) $latitude  : null,
            'longitude'       => $longitude !== null ? (float) $longitude : null,
            'customer'        => $request->customer ? [
                'id'    => $request->customer->id,
                'name'  => $request->customer->name,
                'phone' => $request->customer->phone,
                'area'  => $request->customer->area ?? null,
            ] : null,
            'technician' => $this->formatTechnicianDetails($request->technician),
            'service'    => $request->service ? [
                'id'       => $request->service->id,
                'name'     => $request->service->name,
                'category' => ($cat = $request->service->categories->first()) ? [
                    'id'   => $cat->service_categoryID,
                    'name' => $cat->category_name,
                ] : null,
            ] : null,
            'log_count'  => $logs->count(),
            'latest_log' => $logs->isNotEmpty()
                ? [
                    'action'     => $logs->last()->action,
                    'created_at' => $this->iso($logs->last()->created_at),
                ]
                : null,
        ];
    }

    private function formatSingleRequest(ServiceRequest $request): array
    {
        return [
            'id'          => $request->id,
            'description' => $request->description,
            'status'      => $request->status,
            'created_at'  => $this->iso($request->created_at),
            'updated_at'  => $this->iso($request->updated_at),
            'customer'    => $request->customer ? [
                'id'    => $request->customer->id,
                'name'  => $request->customer->name,
                'phone' => $request->customer->phone,
                'email' => $request->customer->email,
            ] : null,
            'technician' => $this->formatTechnicianDetails($request->technician),
            'service'    => $request->service ? [
                'id'       => $request->service->id,
                'name'     => $request->service->name,
                'category' => ($cat = $request->service->categories->first()) ? [
                    'id'   => $cat->service_categoryID,
                    'name' => $cat->category_name,
                ] : null,
            ] : null,
        ];
    }

    // ──────────────────────────────────────────────────────────
    // Public endpoints
    // ──────────────────────────────────────────────────────────

    public function map(Request $request): JsonResponse
    {
        $this->checkPermission('monitoring.view');
        $this->checkMonitoringRole($request);

        $statuses = $request->filled('status')
            ? array_values(array_intersect(explode(',', (string) $request->status), self::ALL_STATUSES))
            : self::DEFAULT_MAP_STATUSES;

        if (empty($statuses)) {
            $statuses = ['pending', 'accepted'];
        }

        $now              = $this->now();
        $timeoutThreshold = $now->copy()->subMinutes(self::TIMEOUT_MINUTES);
        $pendingDaysBack  = (int) $request->input('pending_days_back', self::PENDING_DAYS_BACK);
        $todayDate        = $now->toDateString();

        $query = ServiceRequest::with(['customer', 'technician.user', 'service.categories', 'logs']);

        // One grouped WHERE so future filters are not short-circuited by OR.
        $query->where(function ($q) use ($statuses, $now, $pendingDaysBack, $todayDate) {
            if (in_array('pending', $statuses, true)) {
                $start = $now->copy()->subDays($pendingDaysBack)->startOfDay();
                $q->where(function ($qq) use ($start) {
                    $qq->where('status', 'pending')
                       ->whereDate('created_at', '>=', $start->toDateString());
                });

                $others = array_values(array_diff($statuses, ['pending']));
                if (!empty($others)) {
                    $q->orWhere(function ($qq) use ($others, $todayDate) {
                        $qq->whereIn('status', $others)->whereDate('created_at', $todayDate);
                    });
                }
                return;
            }

            $q->whereIn('status', $statuses)->whereDate('created_at', $todayDate);
        });

        $models   = $query->orderBy('created_at')->get();
        $requests = $models->map(fn ($r) => $this->formatMapRequest($r, $timeoutThreshold, $now))->values();

        $todayCounts = [];
        foreach (self::ALL_STATUSES as $status) {
            $todayCounts[$status] = $models->where('status', $status)->count();
        }
        $todayCounts['timeout'] = $models
            ->filter(fn ($r) => $r->status === 'pending' && $r->created_at && $r->created_at <= $timeoutThreshold)
            ->count();
        $todayCounts['total'] = $models->count();

        $pendingCounts = [
            'today' => ServiceRequest::whereDate('created_at', $todayDate)
                ->where('status', 'pending')->count(),
        ];
        for ($i = 1; $i <= $pendingDaysBack; $i++) {
            $date = $now->copy()->subDays($i);
            $pendingCounts["day_{$i}"] = [
                'date'  => $date->toDateString(),
                'label' => $date->format('D, M d'),
                'count' => ServiceRequest::whereDate('created_at', $date->toDateString())
                    ->where('status', 'pending')->count(),
            ];
        }
        $pendingCounts['total_pending'] = ServiceRequest::where('status', 'pending')
            ->whereDate('created_at', '>=', $now->copy()->subDays($pendingDaysBack)->startOfDay()->toDateString())
            ->count();

        return $this->successResponse([
            'requests'          => $requests,
            'counts'            => $todayCounts,
            'pending_counts'    => $pendingCounts,
            'pending_days_back' => $pendingDaysBack,
            'timezone'          => self::TIMEZONE,
            'last_updated'      => $now->toIso8601String(),
            'date'              => $todayDate,
        ], 'Map data retrieved');
    }

    public function getNotifications(Request $request): JsonResponse
    {
        $this->checkPermission('monitoring.view');
        $this->checkMonitoringRole($request);

        $now   = $this->now();
        $days  = (int) $request->input('days', 1);
        $start = $now->copy()->subDays($days)->startOfDay();

        $notifications = ServiceRequest::with(['customer', 'service', 'technician.user'])
            ->where('status', 'pending')
            ->whereDate('created_at', '>=', $start->toDateString())
            ->orderBy('created_at')
            ->get()
            ->map(function (ServiceRequest $r) use ($now) {
                $minutesElapsed = $r->created_at
                    ? (int) round($r->created_at->diffInMinutes($now))
                    : 0;

                return [
                    'request_id'      => $r->id,
                    'customer_name'   => $r->customer->name ?? 'Unknown',
                    'service_name'    => $r->service->name ?? 'N/A',
                    'minutes_elapsed' => $minutesElapsed,
                    'created_at'      => $this->iso($r->created_at),
                    'date'            => optional($r->created_at)->toDateString(),
                    'is_timeout'      => $minutesElapsed >= self::TIMEOUT_MINUTES,
                    'technician'      => $this->formatTechnicianDetails($r->technician),
                ];
            })
            ->values();

        return $this->successResponse([
            'notifications' => $notifications,
            'total_pending' => $notifications->count(),
            'timeout_count' => $notifications->where('is_timeout', true)->count(),
            'timezone'      => self::TIMEZONE,
            'timestamp'     => $now->toIso8601String(),
            'date'          => $now->toDateString(),
        ], 'Notifications retrieved');
    }

    public function getStatuses(Request $request): JsonResponse
    {
        $this->checkPermission('monitoring.view');
        $this->checkMonitoringRole($request);

        $todayDate = $this->today();
        $counts    = ServiceRequest::query()
            ->whereDate('created_at', $todayDate)
            ->selectRaw('status, COUNT(*) as total')
            ->groupBy('status')
            ->pluck('total', 'status');

        $result = [];
        foreach (self::ALL_STATUSES as $status) {
            $result[$status] = [
                'count' => (int) ($counts[$status] ?? 0),
                'label' => ucfirst(str_replace('_', ' ', $status)),
                'color' => match ($status) {
                    'pending'     => '#f59e0b',
                    'accepted'    => '#10b981',
                    'on_the_way'  => '#f97316',
                    'arrived'     => '#8b5cf6',
                    'in_progress' => '#8b5cf6',
                    'completed'   => '#22c55e',
                    'rejected'    => '#ef4444',
                    'cancelled'   => '#6b7280',
                    default       => '#9aa0a6',
                },
            ];
        }

        return $this->successResponse([
            'statuses' => $result,
            'total'    => array_sum(array_column($result, 'count')),
            'timezone' => self::TIMEZONE,
            'date'     => $todayDate,
        ], 'Status counts retrieved');
    }

    public function getPendingHistory(Request $request): JsonResponse
    {
        $this->checkPermission('monitoring.view');
        $this->checkMonitoringRole($request);

        $now       = $this->now();
        $daysBack  = (int) $request->input('days', self::PENDING_DAYS_BACK);
        $startDate = $now->copy()->subDays($daysBack)->startOfDay();

        $pendingRequests = ServiceRequest::with(['customer', 'service', 'technician.user'])
            ->where('status', 'pending')
            ->whereDate('created_at', '>=', $startDate->toDateString())
            ->orderBy('created_at')
            ->get()
            ->map(fn (ServiceRequest $r) => [
                'id'          => $r->id,
                'description' => $r->description,
                'created_at'  => $this->iso($r->created_at),
                'date'        => optional($r->created_at)->toDateString(),
                'day_ago'     => $r->created_at ? (int) $r->created_at->diffInDays($now) : null,
                'customer'    => $r->customer ? [
                    'id'    => $r->customer->id,
                    'name'  => $r->customer->name,
                    'phone' => $r->customer->phone,
                ] : null,
                'service'    => $r->service ? ['id' => $r->service->id, 'name' => $r->service->name] : null,
                'technician' => $this->formatTechnicianDetails($r->technician),
            ]);

        $grouped = $pendingRequests
            ->groupBy('date')
            ->map(fn (Collection $items, string $date) => [
                'date'     => $date,
                'label'    => Carbon::parse($date)->format('D, M d'),
                'count'    => $items->count(),
                'requests' => $items,
            ])
            ->values();

        return $this->successResponse([
            'pending_requests' => $pendingRequests,
            'grouped_by_date'  => $grouped,
            'total_pending'    => $pendingRequests->count(),
            'days_back'        => $daysBack,
            'timezone'         => self::TIMEZONE,
            'date_range'       => ['from' => $startDate->toDateString(), 'to' => $now->toDateString()],
        ], 'Pending history retrieved');
    }

    public function getTechnicians(Request $request): JsonResponse
    {
        $this->checkPermission('monitoring.view');
        $this->checkMonitoringRole($request);

        $query = Technician::with(['user', 'services'])
            ->whereHas('user', fn ($q) => $q->where('is_active', true));

        if ($request->filled('online_only')) {
            $query->where('is_online', $request->boolean('online_only'));
        }
        if ($request->filled('verified')) {
            $query->where('verified', $request->boolean('verified'));
        }
        if ($request->filled('area')) {
            $query->where('area', 'like', '%' . $request->string('area') . '%');
        }
        if ($request->filled('search')) {
            $search = (string) $request->input('search');
            $query->where(function ($q) use ($search) {
                $q->whereHas('user', fn ($u) => $u->where('name', 'like', "%{$search}%"))
                  ->orWhere('area', 'like', "%{$search}%");
            });
        }

        // Whitelisted sort — do not accept arbitrary columns from the client.
        $sortField = (string) $request->input('sort_by', 'created_at');
        if (!in_array($sortField, self::SORTABLE, true)) {
            $sortField = 'created_at';
        }
        $sortOrder = strtolower((string) $request->input('sort_order', 'desc')) === 'asc' ? 'asc' : 'desc';

        $formatted = $query->orderBy($sortField, $sortOrder)
            ->get()
            ->map(fn (Technician $t) => $this->formatTechnicianDetails($t, true));

        return $this->successResponse([
            'technicians'  => $formatted,
            'total'        => $formatted->count(),
            'online_count' => $formatted->where('is_online', true)->count(),
            'timezone'     => self::TIMEZONE,
        ], 'Technicians retrieved');
    }

    public function getTechnician($id): JsonResponse
    {
        $this->checkPermission('monitoring.view');
        $this->checkMonitoringRole(request());

        $technician = Technician::with(['user', 'services'])->findOrFail($id);

        return $this->successResponse(
            $this->formatTechnicianDetails($technician, true),
            'Technician details retrieved'
        );
    }

    public function getTechniciansByArea($area): JsonResponse
    {
        $this->checkPermission('monitoring.view');
        $this->checkMonitoringRole(request());

        $formatted = Technician::with(['user', 'services'])
            ->where('area', 'like', "%{$area}%")
            ->whereHas('user', fn ($q) => $q->where('is_active', true))
            ->get()
            ->map(fn (Technician $t) => $this->formatTechnicianDetails($t, true));

        return $this->successResponse([
            'technicians' => $formatted,
            'area'        => $area,
            'total'       => $formatted->count(),
            'timezone'    => self::TIMEZONE,
        ], 'Technicians in area retrieved');
    }

    public function getTechnicianCompletedRequests($id): JsonResponse
    {
        $this->checkPermission('monitoring.view');
        $this->checkMonitoringRole(request());

        $technician = Technician::with('user')->findOrFail($id);

        $requests = ServiceRequest::with(['customer', 'service'])
            ->where('technician_id', $id)
            ->where('status', 'completed')
            ->orderByDesc('updated_at')
            ->get()
            ->map(fn (ServiceRequest $r) => [
                'id'           => $r->id,
                'description'  => $r->description,
                'created_at'   => $this->iso($r->created_at),
                'completed_at' => $this->iso($r->updated_at),
                'customer'     => $r->customer ? [
                    'id'   => $r->customer->id,
                    'name' => $r->customer->name,
                ] : null,
                'service' => $r->service ? [
                    'id'   => $r->service->id,
                    'name' => $r->service->name,
                ] : null,
            ]);

        return $this->successResponse([
            'technician_id'   => $technician->id,
            'technician_name' => $technician->user->name ?? 'Unknown',
            'total_completed' => $requests->count(),
            'requests'        => $requests,
            'timezone'        => self::TIMEZONE,
        ], 'Completed requests retrieved');
    }

    public function callTechnician(Request $request, $id): JsonResponse
    {
        $this->checkPermission('monitoring.manage');
        $this->checkMonitoringRole($request);

        $technician = Technician::with('user')->findOrFail($id);

        if (!$technician->user || !$technician->user->phone) {
            return $this->errorResponse('Technician has no phone number registered.', 422);
        }

        $cleanPhone = $this->formatTanzaniaPhone($technician->user->phone);

        return $this->successResponse([
            'technician_id'   => $technician->id,
            'technician_name' => $technician->user->name,
            'phone_number'    => $technician->user->phone,
            'call_url'        => 'tel:+' . $cleanPhone,
            'whatsapp_url'    => 'https://wa.me/' . $cleanPhone,
            'request_id'      => $request->input('request_id'),
            'technician'      => $this->formatTechnicianDetails($technician),
            'timezone'        => self::TIMEZONE,
        ], 'Call technician');
    }

    public function getRequestLogs($id): JsonResponse
    {
        $this->checkPermission('monitoring.view');
        $this->checkMonitoringRole(request());

        $logs = RequestLog::with('user')
            ->where('request_id', $id)
            ->orderByDesc('created_at')
            ->get()
            ->map(fn (RequestLog $log) => [
                'id'         => $log->id,
                'action'     => $log->action,
                'old_status' => $log->old_status,
                'new_status' => $log->new_status,
                'notes'      => $log->notes,
                'created_at' => $this->iso($log->created_at),
                'user'       => $log->user ? [
                    'id'   => $log->user->id,
                    'name' => $log->user->name,
                ] : null,
            ]);

        return $this->successResponse($logs, 'Request logs retrieved');
    }

    public function getRequestTracking($id): JsonResponse
    {
        $this->checkPermission('monitoring.view');
        $this->checkMonitoringRole(request());

        $serviceRequest = ServiceRequest::with(['technician.user', 'customer'])->findOrFail($id);
        $technician     = $serviceRequest->technician;

        $customerLat = $serviceRequest->latitude;
        $customerLng = $serviceRequest->longitude;
        $techLat     = $technician?->latitude;
        $techLng     = $technician?->longitude;

        $distance   = null;
        $etaMinutes = null;
        $eta        = null;

        if ($customerLat !== null && $customerLng !== null && $techLat !== null && $techLng !== null) {
            $distance   = $this->haversineDistance(
                (float) $customerLat, (float) $customerLng,
                (float) $techLat,     (float) $techLng
            );
            $etaMinutes = round($distance / self::AVG_SPEED_KMH * 60, 1);
            $eta        = $this->now()->addMinutes($etaMinutes)->toIso8601String();
        }

        return $this->successResponse([
            'request_id' => $serviceRequest->id,
            'status'     => $serviceRequest->status,
            'technician_location' => [
                'lat' => $techLat !== null ? (float) $techLat : null,
                'lng' => $techLng !== null ? (float) $techLng : null,
            ],
            'customer_location' => [
                'lat' => $customerLat !== null ? (float) $customerLat : null,
                'lng' => $customerLng !== null ? (float) $customerLng : null,
            ],
            'technician'    => $this->formatTechnicianDetails($technician),
            'distance_km'   => $distance !== null ? round($distance, 2) : null,
            'eta_minutes'   => $etaMinutes,
            'eta'           => $eta,
            'last_updated'  => $this->iso($technician?->last_activity_at),
            'timezone'      => self::TIMEZONE,
            'server_time'   => $this->now()->toIso8601String(),
        ], 'Tracking data retrieved');
    }

    public function updateStatus(Request $request, $id): JsonResponse
    {
        $this->checkPermission('monitoring.manage');
        $this->checkMonitoringRole($request);

        $validator = Validator::make($request->all(), [
            'status'        => 'required|in:' . implode(',', self::ALL_STATUSES),
            'notes'         => 'nullable|string',
            'technician_id' => 'nullable|exists:technicians,id',
            'rating'        => 'nullable|numeric|min:1|max:5',
        ]);

        if ($validator->fails()) {
            return $this->errorResponse($validator->errors()->first(), 422);
        }

        $serviceRequest = ServiceRequest::findOrFail($id);
        $oldStatus      = $serviceRequest->status;
        $newStatus      = (string) $request->input('status');

        DB::beginTransaction();
        try {
            if ($newStatus === 'accepted' && $request->filled('technician_id')) {
                $serviceRequest->technician_id = $request->input('technician_id');
            }

            $serviceRequest->status = $newStatus;
            $serviceRequest->save();

            $this->logRequestAction(
                $serviceRequest->id,
                (int) $request->user()->id,
                'status_update',
                $oldStatus,
                $newStatus,
                $request->input('notes') ?? "Status changed from {$oldStatus} to {$newStatus}",
                $request->ip()
            );

            if ($newStatus === 'completed') {
                $this->handleCompletedRequest($serviceRequest, $request, $oldStatus);
            }

            DB::commit();
        } catch (\Throwable $e) {
            DB::rollBack();
            Log::error('Monitoring update status error: ' . $e->getMessage(), [
                'request_id' => $id,
                'trace'      => $e->getTraceAsString(),
            ]);
            return $this->serverError('Failed to update status.');
        }

        $serviceRequest->refresh()->load(['technician.user', 'customer', 'service.categories']);

        return $this->successResponse([
            'request'    => $this->formatSingleRequest($serviceRequest),
            'technician' => $this->formatTechnicianDetails($serviceRequest->technician),
            'logs'       => $this->requestLogsArray($serviceRequest->id),
            'message'    => $newStatus === 'completed'
                ? 'Request marked as completed successfully! Technician stats updated.'
                : 'Status updated successfully',
        ], 'Status updated successfully');
    }

    public function completeRequest(Request $request, $id): JsonResponse
    {
        $this->checkPermission('monitoring.manage');
        $this->checkMonitoringRole($request);

        $validator = Validator::make($request->all(), [
            'notes'  => 'nullable|string',
            'rating' => 'nullable|numeric|min:1|max:5',
        ]);

        if ($validator->fails()) {
            return $this->errorResponse($validator->errors()->first(), 422);
        }

        $serviceRequest = ServiceRequest::findOrFail($id);

        if (!in_array($serviceRequest->status, ['accepted', 'on_the_way', 'arrived', 'in_progress'], true)) {
            return $this->errorResponse(
                'Only accepted, on_the_way, arrived, or in-progress requests can be marked as completed.',
                422
            );
        }

        $oldStatus = $serviceRequest->status;

        DB::beginTransaction();
        try {
            $serviceRequest->status = 'completed';
            $serviceRequest->save();

            $this->logRequestAction(
                $serviceRequest->id,
                (int) $request->user()->id,
                'completed',
                $oldStatus,
                'completed',
                $request->input('notes') ?? 'Request completed by technician',
                $request->ip()
            );

            $this->handleCompletedRequest($serviceRequest, $request, $oldStatus);

            DB::commit();
        } catch (\Throwable $e) {
            DB::rollBack();
            Log::error('Complete request error: ' . $e->getMessage(), ['request_id' => $id]);
            return $this->serverError('Failed to complete request.');
        }

        $serviceRequest->refresh()->load(['technician.user', 'customer', 'service.categories']);

        return $this->successResponse([
            'request'    => $this->formatSingleRequest($serviceRequest),
            'technician' => $this->formatTechnicianDetails($serviceRequest->technician),
            'message'    => 'Request completed successfully!',
        ], 'Request completed successfully');
    }

    // ──────────────────────────────────────────────────────────
    // Private handlers
    // ──────────────────────────────────────────────────────────

    private function handleCompletedRequest(
        ServiceRequest $request,
        Request $httpRequest,
        string $oldStatus
    ): void {
        $technician = $request->technician;
        if (!$technician) {
            Log::warning('No technician found for completed request', ['request_id' => $request->id]);
            return;
        }

        // Recalculate the aggregate rating from reviews, and bump the count.
        $technician->increment('completed_jobs_count');
        $technician->recalculateRating();

        if ($httpRequest->filled('rating')) {
            $rating = (float) $httpRequest->input('rating');
            // Store the customer-provided rating if you have a review table;
            // otherwise keep the recalculated average. Do NOT hand-roll the
            // average here — it drifts.
            Log::info('Completed request with manual rating', [
                'technician_id' => $technician->id,
                'rating'        => $rating,
            ]);
        }

        $this->logRequestAction(
            $request->id,
            (int) $httpRequest->user()->id,
            'completed',
            $oldStatus,
            'completed',
            $httpRequest->input('notes') ?? 'Request completed successfully',
            $httpRequest->ip()
        );
    }

    /**
     * Same data as getRequestLogs(), but as a plain array (safe to embed
     * inside another response).
     */
    private function requestLogsArray(int $requestId): array
    {
        return RequestLog::with('user')
            ->where('request_id', $requestId)
            ->orderByDesc('created_at')
            ->get()
            ->map(fn (RequestLog $log) => [
                'id'         => $log->id,
                'action'     => $log->action,
                'old_status' => $log->old_status,
                'new_status' => $log->new_status,
                'notes'      => $log->notes,
                'created_at' => $this->iso($log->created_at),
                'user'       => $log->user ? ['id' => $log->user->id, 'name' => $log->user->name] : null,
            ])
            ->all();
    }
}