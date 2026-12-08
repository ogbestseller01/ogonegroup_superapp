<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Api\BaseApiController;
use App\Models\Job;
use App\Models\ServiceRequest;
use App\Models\Technician;
use App\Models\Ticket;
use App\Models\User;
use App\Traits\FinanceRangeTrait;
use Carbon\Carbon;
use Carbon\CarbonPeriod;
use Illuminate\Database\Eloquent\SoftDeletingScope;
use Illuminate\Http\Request;
use PhpOffice\PhpSpreadsheet\Spreadsheet;
use PhpOffice\PhpSpreadsheet\Writer\Xlsx;

class ReportController extends BaseApiController
{
    use FinanceRangeTrait;

    private const DOMAINS = ['customers', 'requests', 'technicians', 'jobs', 'tickets'];

    public function summary(Request $request)
    {
        [$start, $end, $range] = $this->reportRange($request);
        $type = $request->input('type', 'all');
        $status = $request->input('status');

        if ($type !== 'all') {
            if (!$this->isValidType($type)) {
                return $this->invalidTypeResponse($type);
            }

            return $this->successResponse(array_merge(
                ['range' => $this->rangePayload($start, $end, $range), 'type' => $type],
                $this->buildSummary($type, $start, $end, $status)
            ));
        }

        $summaries = [];
        $totals = [];
        foreach (self::DOMAINS as $domain) {
            $summaries[$domain] = $this->buildSummary($domain, $start, $end, $status);
            $totals[$domain] = $summaries[$domain]['totals']['count'];
        }

        return $this->successResponse(array_merge([
            'range'           => $this->rangePayload($start, $end, $range),
            'combined_totals' => $totals,
        ], $summaries));
    }

    public function trends(Request $request)
    {
        [$start, $end, $range] = $this->reportRange($request);
        $granularity = $this->resolveGranularity($request, $range);
        $type = $request->input('type', 'all');

        if ($type !== 'all') {
            if (!$this->isValidType($type)) {
                return $this->invalidTypeResponse($type);
            }

            return $this->successResponse([
                'type'        => $type,
                'granularity' => $granularity,
                'buckets'     => $this->buildBuckets($start, $end, $granularity, $type, $request->input('status')),
            ]);
        }

        return $this->successResponse([
            'granularity' => $granularity,
            'buckets'     => $this->buildBuckets($start, $end, $granularity),
        ]);
    }

    /**
     * Paginated list by default.
     * With ?view=table it returns { columns, rows } (all rows) for the print screen.
     */
    public function detailed(Request $request)
    {
        $type = $request->input('type');

        if (!$type || !$this->isValidType($type)) {
            return $this->invalidTypeResponse($type, true);
        }

        [$start, $end] = $this->reportRange($request);
        $status = $request->input('status');
        $search = $request->input('search');

        if ($request->input('view') === 'table') {
            return $this->successResponse($this->tableData($type, $start, $end, $status, $search));
        }

        return $this->successResponse(
            $this->baseQuery($type, $start, $end, $status, $search)
                ->orderBy('created_at', 'desc')
                ->paginate($request->input('per_page', 10))
        );
    }

    public function overview(Request $request)
    {
        [$start, $end, $range] = $this->reportRange($request);
        [$prevStart, $prevEnd] = $this->previousPeriod($start, $end);
        $status = $request->input('status');

        $headline = [];
        foreach (self::DOMAINS as $domain) {
            $current = $this->buildSummary($domain, $start, $end, $status)['totals']['count'];
            $previous = $this->buildSummary($domain, $prevStart, $prevEnd, $status)['totals']['count'];

            $headline[$domain] = [
                'count'  => $current,
                'growth' => $this->growth($current, $previous),
            ];
        }

        $granularity = $this->resolveGranularity($request, $range);

        return $this->successResponse([
            'range'          => $this->rangePayload($start, $end, $range),
            'previous_range' => $this->rangePayload($prevStart, $prevEnd, null),
            'headline'       => $headline,
            'trend'          => [
                'granularity' => $granularity,
                'buckets'     => $this->buildBuckets($start, $end, $granularity),
            ],
        ]);
    }

    public function export(Request $request)
    {
        [$start, $end] = $this->reportRange($request);
        $status = $request->input('status');
        $search = $request->input('search');
        $format = $request->input('format', 'csv');
        $type = $request->input('type', 'all');

        if ($type === 'all') {
            if ($format !== 'xlsx') {
                return $this->errorResponse(
                    "Combined export only supports format=xlsx (each domain has different columns). Pass a specific ?type= for csv.",
                    422
                );
            }

            return $this->exportCombined($start, $end, $status);
        }

        if (!$this->isValidType($type)) {
            return $this->invalidTypeResponse($type);
        }

        [$headers, $rows, $mapRow, $filename] = $this->exportDataFor($type, $start, $end, $status, $search);

        return $format === 'xlsx'
            ? $this->exportExcel($rows, $headers, $filename, $mapRow)
            : $this->exportCsv($rows, $headers, $filename, $mapRow);
    }

    /* ---------------------------------------------------------------- */

    /** Accepts ?from=&to= and otherwise falls back to the trait's range. */
    private function reportRange(Request $request): array
    {
        if ($request->filled('from') && $request->filled('to')) {
            return [
                Carbon::parse($request->input('from'))->startOfDay(),
                Carbon::parse($request->input('to'))->endOfDay(),
                'custom',
            ];
        }

        return $this->resolveRange($request);
    }

    private function isValidType(?string $type): bool
    {
        return in_array($type, self::DOMAINS, true);
    }

    private function invalidTypeResponse(?string $type, bool $required = false)
    {
        $message = $required
            ? "A ?type= is required. Expected one of: " . implode(', ', self::DOMAINS)
            : "Invalid type '{$type}'. Expected one of: " . implode(', ', self::DOMAINS) . ', or all';

        return $this->errorResponse($message, 422);
    }

    private function rangePayload(Carbon $start, Carbon $end, ?string $range): array
    {
        return array_filter([
            'start' => $start->toDateString(),
            'end'   => $end->toDateString(),
            'label' => $range,
        ], fn ($v) => $v !== null);
    }

    private function previousPeriod(Carbon $start, Carbon $end): array
    {
        $seconds = max($start->diffInSeconds($end), 1);
        $prevEnd = $start->copy()->subSecond();
        $prevStart = $prevEnd->copy()->subSeconds($seconds);

        return [$prevStart, $prevEnd];
    }

    private function growth($current, $previous): float
    {
        if ((float) $previous == 0.0) {
            return $current > 0 ? 100.0 : 0.0;
        }

        return round((($current - $previous) / $previous) * 100, 2);
    }

    private function statusColumn(string $type): string
    {
        return $type === 'technicians' ? 'verification_status' : 'status';
    }

    /** Include the request even if it was soft deleted. */
    private function withDeleted(): \Closure
    {
        return fn ($q) => $q->withoutGlobalScope(SoftDeletingScope::class);
    }

    private function baseQuery(string $type, Carbon $start, Carbon $end, ?string $status = null, ?string $search = null)
    {
        $query = match ($type) {
            'customers'   => User::role('CUSTOMER'),
            'requests'    => ServiceRequest::query(),
            'technicians' => Technician::query(),
            'jobs'        => Job::query(),
            'tickets'     => Ticket::query(),
        };

        $query->whereBetween('created_at', [$start, $end]);

        if ($status && $status !== 'all') {
            $query->where($this->statusColumn($type), $status);
        }

        if ($search) {
            $this->applySearch($query, $type, $search);
        }

        match ($type) {
            'requests'    => $query->with(['customer', 'technician.user', 'service']),
            'technicians' => $query->with('user'),
            'jobs'        => $query->with([
                'customer', 'technician.user',
                'request' => $this->withDeleted(), 'request.service',
            ]),
            'tickets'     => $query->with([
                'job.customer', 'job.technician.user',
                'job.request' => $this->withDeleted(),
            ]),
            default       => null,
        };

        return $query;
    }

    private function buildSummary(string $type, Carbon $start, Carbon $end, ?string $status): array
    {
        $query = $this->baseQuery($type, $start, $end, $status)->setEagerLoads([]);
        $column = $this->statusColumn($type);

        $breakdown = (clone $query)
            ->selectRaw("{$column} as status, count(*) as total")
            ->groupBy($column)
            ->get()
            ->map(fn ($r) => ['status' => $r->status, 'total' => (int) $r->total]);

        // response key => status value in the database
        $statuses = match ($type) {
            'customers'   => ['active' => 'active', 'pending' => 'pending', 'suspended' => 'suspended'],
            'requests'    => [
                'pending' => 'pending', 'accepted' => 'accepted', 'completed' => 'completed',
                'on_the_way' => 'on_the_way', 'rejected' => 'rejected', 'cancelled' => 'cancelled',
            ],
            'technicians' => ['approved' => 'approved', 'pending' => 'pending'],
            'jobs'        => ['pending' => 'pending', 'on_progress' => 'on-progress', 'completed' => 'completed'],
            'tickets'     => ['on_progress' => 'on-progress', 'completed' => 'completed'],
        };

        $totals = ['count' => (clone $query)->count()];
        foreach ($statuses as $key => $value) {
            $totals[$key] = (clone $query)->where($column, $value)->count();
        }

        if ($type === 'technicians') {
            $totals['online'] = (clone $query)->where('is_online', true)->count();
        }

        return ['totals' => $totals, 'status_breakdown' => $breakdown];
    }

    private function buildBuckets(Carbon $start, Carbon $end, string $granularity, ?string $type = null, ?string $status = null): array
    {
        $unit = $this->bucketUnit($granularity);
        $buckets = [];

        foreach (CarbonPeriod::create($start, "1 {$unit}", $end) as $date) {
            $bStart = $date->copy()->startOf($unit);
            $bEnd   = $date->copy()->endOf($unit);

            $bucket = [
                'label' => $this->bucketLabel($bStart, $unit),
                'date'  => $bStart->toDateString(),
            ];

            if ($type) {
                $bucket['count'] = $this->baseQuery($type, $bStart, $bEnd, $status)->count();
            } else {
                foreach (self::DOMAINS as $domain) {
                    $bucket[$domain] = $this->baseQuery($domain, $bStart, $bEnd)->count();
                }
            }

            $buckets[] = $bucket;
        }

        return $buckets;
    }

    private function applySearch($query, string $type, string $search): void
    {
        $like = "%{$search}%";
        $requestMatches = fn ($r) => $r->withoutGlobalScope(SoftDeletingScope::class)
            ->where('description', 'LIKE', $like);

        match ($type) {
            'customers' => $query->where(function ($q) use ($like) {
                $q->where('name', 'LIKE', $like)
                  ->orWhere('email', 'LIKE', $like)
                  ->orWhere('phone', 'LIKE', $like);
            }),
            'requests' => $query->where(function ($q) use ($like) {
                $q->where('description', 'LIKE', $like)
                  ->orWhereHas('customer', fn ($u) => $u->where('name', 'LIKE', $like)
                      ->orWhere('email', 'LIKE', $like)
                      ->orWhere('phone', 'LIKE', $like))
                  ->orWhereHas('technician.user', fn ($u) => $u->where('name', 'LIKE', $like))
                  ->orWhereHas('service', fn ($s) => $s->where('name', 'LIKE', $like));
            }),
            'technicians' => $query->where(function ($q) use ($like) {
                $q->where('area', 'LIKE', $like)
                  ->orWhereHas('user', fn ($u) => $u->where('name', 'LIKE', $like)
                      ->orWhere('email', 'LIKE', $like));
            }),
            'jobs' => $query->where(function ($q) use ($like, $requestMatches) {
                $q->where('job_number', 'LIKE', $like)
                  ->orWhereHas('customer', fn ($u) => $u->where('name', 'LIKE', $like))
                  ->orWhereHas('technician.user', fn ($u) => $u->where('name', 'LIKE', $like))
                  ->orWhereHas('request', $requestMatches);
            }),
            'tickets' => $query->where(function ($q) use ($like, $requestMatches) {
                $q->where('ticket_number', 'LIKE', $like)
                  ->orWhere('title', 'LIKE', $like)
                  ->orWhereHas('job.request', $requestMatches);
            }),
        };
    }

    private function exportDataFor(string $type, Carbon $start, Carbon $end, ?string $status, ?string $search = null): array
    {
        $rows = $this->baseQuery($type, $start, $end, $status, $search)
            ->orderBy('created_at', 'desc')
            ->get();

        $date = fn ($row) => optional($row->created_at)->format('Y-m-d H:i');

        [$headers, $mapRow] = match ($type) {
            'customers' => [
                ['No.', 'Name', 'Email', 'Phone', 'Status', 'Active', 'Created At'],
                fn ($row, $i) => [
                    $i + 1, $row->name, $row->email, $row->phone ?? '-',
                    $row->status, $row->is_active ? 'Yes' : 'No', $date($row),
                ],
            ],
            'requests' => [
                ['No.', 'Customer', 'Technician', 'Service', 'Status', 'Description', 'Created At'],
                fn ($row, $i) => [
                    $i + 1, $row->customer->name ?? '-', $row->technician->user->name ?? '-',
                    $row->service->name ?? '-', $row->status, $row->description ?? '-', $date($row),
                ],
            ],
            'technicians' => [
                ['No.', 'Name', 'Email', 'Area', 'Rating', 'Verification Status', 'Online', 'Created At'],
                fn ($row, $i) => [
                    $i + 1, $row->user->name ?? '-', $row->user->email ?? '-', $row->area,
                    $row->rating, $row->verification_status, $row->is_online ? 'Yes' : 'No', $date($row),
                ],
            ],
            'jobs' => [
                ['No.', 'Job #', 'Customer', 'Technician', 'Service', 'Request Description', 'Status', 'Created At'],
                fn ($row, $i) => [
                    $i + 1, $row->job_number, $row->customer->name ?? '-',
                    $row->technician->user->name ?? '-', $row->request->service->name ?? '-',
                    $row->request->description ?? '-', $row->status, $date($row),
                ],
            ],
            'tickets' => [
                ['No.', 'Ticket #', 'Title', 'Job #', 'Customer', 'Request Description', 'Status', 'Created At'],
                fn ($row, $i) => [
                    $i + 1, $row->ticket_number, $row->title, $row->job->job_number ?? '-',
                    $row->job->customer->name ?? '-', $row->job->request->description ?? '-',
                    $row->status, $date($row),
                ],
            ],
        };

        return [$headers, $rows, $mapRow, "{$type}_report_" . now()->format('Y-m-d_His')];
    }

    private function tableData(string $type, Carbon $start, Carbon $end, ?string $status, ?string $search): array
    {
        [$headers, $rows, $mapRow] = $this->exportDataFor($type, $start, $end, $status, $search);

        $keys = array_map(fn ($i) => "c{$i}", array_keys($headers));

        return [
            'columns' => array_map(fn ($key, $label) => ['key' => $key, 'label' => $label], $keys, $headers),
            'rows'    => $rows->values()
                ->map(fn ($row, $i) => array_combine($keys, $mapRow($row, $i)))
                ->all(),
        ];
    }

    private function exportCombined(Carbon $start, Carbon $end, ?string $status)
    {
        $spreadsheet = new Spreadsheet();
        $spreadsheet->removeSheetByIndex(0);

        foreach (self::DOMAINS as $type) {
            [$headers, $rows, $mapRow] = $this->exportDataFor($type, $start, $end, $status);

            $sheet = $spreadsheet->createSheet();
            $sheet->setTitle(ucfirst($type));
            $sheet->fromArray($headers, null, 'A1');

            $rowIndex = 2;
            foreach ($rows as $index => $row) {
                $sheet->fromArray($mapRow($row, $index), null, "A{$rowIndex}");
                $rowIndex++;
            }

            foreach (range('A', $sheet->getHighestColumn()) as $col) {
                if (str_contains((string) $sheet->getCell("{$col}1")->getValue(), 'Description')) {
                    $sheet->getColumnDimension($col)->setWidth(60);
                    $sheet->getStyle("{$col}:{$col}")->getAlignment()->setWrapText(true);
                } else {
                    $sheet->getColumnDimension($col)->setAutoSize(true);
                }
            }
        }

        $filename = 'report_all_' . now()->format('Y-m-d_His') . '.xlsx';
        $writer = new Xlsx($spreadsheet);

        return response()->streamDownload(function () use ($writer) {
            $writer->save('php://output');
        }, $filename, [
            'Content-Type' => 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        ]);
    }
}