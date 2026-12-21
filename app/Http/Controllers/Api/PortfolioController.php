<?php

namespace App\Http\Controllers\Api;

use App\Models\Portfolio;
use App\Models\Technician;
use Illuminate\Http\Request;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Storage;

class PortfolioController extends BaseApiController
{
    /**
     * Turn debug logging on/off. Logs go to storage/logs/laravel.log
     * Filter with:  tail -f storage/logs/laravel.log | grep PORTFOLIO-DEBUG
     * SPEED: now false for production (it logged every payload and the user's
     * full permission list on each status change). Set to true only while debugging.
     */
    private const DEBUG = false;

    /**
     * GET /v3/portfolios
     * Admin list: paginated, searchable, filterable by technician and status.
     * Includes drafts.
     *
     * GET /v1/portfolios/{technicianId} (public) also lands here. It is limited
     * to that technician's published posts.
     */
    public function index(Request $request)
    {
        $query = Portfolio::with(['technician.user', 'images']);

        // Public route: never expose drafts or other technicians' posts
        $publicTechnicianId = $request->route('technicianId');
        if ($publicTechnicianId !== null) {
            $query->where('technician_id', $publicTechnicianId)
                  ->where('status', Portfolio::STATUS_PUBLISHED);
        }

        // Filter by specific technician
        if ($request->filled('technician_id') && $request->technician_id !== 'all') {
            $query->where('technician_id', $request->technician_id);
        }

        // Filter by status (draft | published)
        if (in_array($request->query('status'), [Portfolio::STATUS_DRAFT, Portfolio::STATUS_PUBLISHED], true)) {
            $query->where('status', $request->query('status'));
        }

        // Search by technician name or email (if search term is provided)
        if ($request->filled('search')) {
            $search = $request->search;
            $query->whereHas('technician.user', function ($q) use ($search) {
                $q->where('name', 'LIKE', "%{$search}%")
                  ->orWhere('email', 'LIKE', "%{$search}%");
            });
        }

        $perPage = $request->input('per_page', 10);
        $portfolios = $query->orderByDesc('created_at')->paginate($perPage);

        // Map the paginated items through the existing serialize() helper
        $items = collect($portfolios->items())->map(fn ($p) => $this->serialize($p))->values();

        return $this->successResponse([
            'data' => $items,
            'pagination' => [
                'total'        => $portfolios->total(),
                'per_page'     => $portfolios->perPage(),
                'current_page' => $portfolios->currentPage(),
                'last_page'    => $portfolios->lastPage(),
                'from'         => $portfolios->firstItem(),
                'to'           => $portfolios->lastItem(),
            ]
        ], 'Portfolios retrieved successfully');
    }

    /** GET /v3/portfolios/technician/{id} - published only */
    public function getByTechnician($technicianId)
    {
        $technician = Technician::find($technicianId);
        if (!$technician) {
            return $this->notFound('Technician not found.');
        }

        $portfolios = Portfolio::published()
            ->with('images')
            ->where('technician_id', $technician->id)
            ->orderByDesc('created_at')
            ->get()
            ->map(fn ($p) => $this->serialize($p))
            ->values();

        return $this->successResponse([
            'portfolios' => $portfolios,
        ], 'Portfolios retrieved successfully');
    }

    /** GET /v3/portfolios/my - published only */
    public function myPortfolios(Request $request)
    {
        $technician = $request->user()->technician;
        if (!$technician) {
            return $this->forbidden('Only technicians can view their own portfolios.');
        }

        $list = Portfolio::published()
            ->with('images')
            ->where('technician_id', $technician->id)
            ->orderByDesc('created_at')
            ->get()
            ->map(fn ($p) => $this->serialize($p))
            ->values();

        return $this->successResponse($list, 'Portfolios retrieved successfully');
    }

    /** POST /v3/portfolios - always published (drafts are set from the web admin) */
    public function store(Request $request)
    {
        $technician = $request->user()->technician;
        if (!$technician) {
            return $this->forbidden('Only technicians can add portfolio items.');
        }

        $request->validate([
            'images'   => 'required|array|min:1|max:10',
            'images.*' => 'image|mimes:jpg,jpeg,png,webp|max:5120',
        ]);

        $paths = [];

        // All or nothing: no empty post is left behind if a photo fails.
        try {
            $portfolio = DB::transaction(function () use ($request, $technician, &$paths) {
                $portfolio = Portfolio::create([
                    'technician_id' => $technician->id,
                    'status'        => Portfolio::STATUS_PUBLISHED,
                    'published_at'  => now(),
                ]);

                foreach ($request->file('images') as $file) {
                    $path = $this->storeImage($file);
                    $paths[] = $path;
                    $portfolio->images()->create(['image' => $path]);
                }

                return $portfolio;
            });
        } catch (\Throwable $e) {
            $this->removeFiles($paths);
            Log::error('Portfolio create failed', [
                'technician_id' => $technician->id,
                'error'         => $e->getMessage(),
            ]);
            throw $e;
        }

        return $this->created(
            $this->serialize($portfolio->load('images')),
            'Portfolio post created successfully.'
        );
    }

    /** PUT /v3/portfolios/{id} (multipart + _method=PUT) - status is never changed here */
    public function update(Request $request, $id)
    {
        $portfolio  = Portfolio::with('images')->findOrFail($id);
        $technician = $request->user()->technician;

        if (!$technician || $technician->id != $portfolio->technician_id) {
            return $this->forbidden('Unauthorized.');
        }

        $request->validate([
            'images'             => 'nullable|array|max:10',
            'images.*'           => 'image|mimes:jpg,jpeg,png,webp|max:5120',
            'delete_image_ids'   => 'nullable|array',
            'delete_image_ids.*' => 'integer',
        ]);

        $newPaths = [];
        $oldPaths = [];

        try {
            DB::transaction(function () use ($request, $portfolio, &$newPaths, &$oldPaths) {
                if ($request->filled('delete_image_ids')) {
                    $toDelete = $portfolio->images()
                        ->whereIn('id', $request->input('delete_image_ids'))
                        ->get();

                    foreach ($toDelete as $img) {
                        $oldPaths[] = $img->image;
                        $img->delete();
                    }
                }

                if ($request->hasFile('images')) {
                    foreach ($request->file('images') as $file) {
                        $path = $this->storeImage($file);
                        $newPaths[] = $path;
                        $portfolio->images()->create(['image' => $path]);
                    }
                }
            });
        } catch (\Throwable $e) {
            $this->removeFiles($newPaths);
            Log::error('Portfolio update failed', [
                'portfolio_id' => $portfolio->id,
                'error'        => $e->getMessage(),
            ]);
            throw $e;
        }

        // Old files are removed only after the database change succeeded.
        $this->removeFiles($oldPaths);

        return $this->successResponse(
            $this->serialize($portfolio->fresh('images')),
            'Portfolio post updated successfully.'
        );
    }

    /**
     * PATCH /v3/portfolios/{id}/status   body: status = draft | published
     * Admin / Manager (or the owner) can publish or move a portfolio to draft.
     *
     * DEBUG: every step is logged with the prefix [PORTFOLIO-DEBUG][setStatus].
     * The LAST step you see in laravel.log is where it stopped.
     */
    public function setStatus(Request $request, $id)
    {
        $this->dbg('setStatus:1-hit', [
            'id'      => $id,
            'method'  => $request->method(),
            'path'    => $request->path(),
            'payload' => $request->all(),
            'ip'      => $request->ip(),
        ]);

        // Validation errors (422) are thrown as exceptions by Laravel, so log first.
        try {
            $request->validate([
                'status' => 'required|in:' . Portfolio::STATUS_DRAFT . ',' . Portfolio::STATUS_PUBLISHED,
            ]);
        } catch (\Illuminate\Validation\ValidationException $e) {
            $this->dbg('setStatus:1a-VALIDATION FAILED (422)', [
                'errors'  => $e->errors(),
                'payload' => $request->all(),
            ]);
            throw $e;
        }

        $this->dbg('setStatus:2-validation passed', ['status' => $request->input('status')]);

        // findOrFail -> 404 when missing. Log it before it throws.
        $portfolio = Portfolio::with(['images', 'technician.user'])->find($id);
        if (!$portfolio) {
            $this->dbg('setStatus:2a-PORTFOLIO NOT FOUND (404)', ['id' => $id]);
            abort(404, 'Portfolio not found.');
        }

        $this->dbg('setStatus:3-portfolio loaded', [
            'portfolio_id'   => $portfolio->id,
            'current_status' => $portfolio->status,
            'technician_id'  => $portfolio->technician_id,
            'image_count'    => $portfolio->images->count(),
            'published_at'   => optional($portfolio->published_at)->toDateTimeString(),
        ]);

        $user = $request->user();

        if (!$user) {
            $this->dbg('setStatus:3a-NO AUTHENTICATED USER (401)');
            return $this->forbidden('Unauthenticated.');
        }

        $isOwner = $user->technician && $user->technician->id == $portfolio->technician_id;

        // FIXED: Check Spatie permissions to match React frontend `can('portfolios.edit')`
        $hasAdminRole = $user->hasAnyRole(['ADMINISTRATOR', 'MANAGER', 'ADMIN', 'SUPER_ADMIN']);
        $hasEditPerm  = $user->can('portfolios.edit');
        $isAdmin      = $hasAdminRole || $hasEditPerm;

        $this->dbg('setStatus:4-permission check', [
            'user_id'        => $user->id,
            'user_email'     => $user->email,
            'roles'          => $user->getRoleNames()->values()->all(),
            'portfolio_perms' => $user->getAllPermissions()
                ->pluck('name')
                ->filter(fn ($n) => str_starts_with($n, 'portfolios.'))
                ->values()
                ->all(),
            'has_technician_profile' => (bool) $user->technician,
            'user_technician_id'     => optional($user->technician)->id,
            'isOwner'        => $isOwner,
            'hasAdminRole'   => $hasAdminRole,
            'hasEditPerm'    => $hasEditPerm,
            'isAdmin'        => $isAdmin,
        ]);

        if (!($isOwner || $isAdmin)) {
            $this->dbg('setStatus:4a-FORBIDDEN (403)', [
                'reason' => 'not owner, no admin role and no portfolios.edit permission',
            ]);
            return $this->forbidden('Unauthorized. You do not have permission to change status.');
        }

        $status = $request->input('status');

        if ($status === Portfolio::STATUS_PUBLISHED && $portfolio->images->isEmpty()) {
            $this->dbg('setStatus:5a-REJECTED (422)', ['reason' => 'publishing a portfolio with no images']);
            return $this->errorResponse('A published portfolio needs at least one photo.', 422);
        }

        if ($status === Portfolio::STATUS_PUBLISHED && !$portfolio->published_at) {
            $portfolio->published_at = now();
        }
        $portfolio->status = $status;

        $this->dbg('setStatus:5-saving', [
            'new_status'   => $portfolio->status,
            'is_dirty'     => $portfolio->isDirty(),
            'dirty_fields' => $portfolio->getDirty(),
        ]);

        try {
            $saved = $portfolio->save();
        } catch (\Throwable $e) {
            $this->dbg('setStatus:5b-SAVE EXCEPTION (500)', [
                'message' => $e->getMessage(),
                'file'    => $e->getFile(),
                'line'    => $e->getLine(),
            ]);
            throw $e;
        }

        $this->dbg('setStatus:6-saved', [
            'save_returned'  => $saved,
            'status_in_db'   => Portfolio::whereKey($portfolio->id)->value('status'),
        ]);

        return $this->successResponse(
            $this->serialize($portfolio),
            $status === Portfolio::STATUS_DRAFT ? 'Portfolio moved to draft.' : 'Portfolio published.'
        );
    }

    /** DELETE /v3/portfolios/{id} */
    public function destroy(Request $request, $id)
    {
        $portfolio  = Portfolio::with('images')->findOrFail($id);
        $technician = $request->user()->technician;

        if (!$technician || $technician->id != $portfolio->technician_id) {
            return $this->forbidden('Unauthorized.');
        }

        $this->deleteFiles($portfolio);
        $portfolio->delete();

        return $this->successResponse(null, 'Portfolio post deleted.');
    }

    /**
     * DELETE /v3/admin/portfolios/{id}
     * Admin / Manager (or a user with portfolios.delete) can delete any portfolio.
     * (Referenced by routes/api.php and by deletePortfolioAdmin() in the React service.)
     */
    public function destroyAdmin(Request $request, $id)
    {
        $portfolio = Portfolio::with('images')->findOrFail($id);
        $user      = $request->user();

        $isAdmin = $user->hasAnyRole(['ADMINISTRATOR', 'MANAGER', 'ADMIN', 'SUPER_ADMIN'])
                   || $user->can('portfolios.delete');

        $this->dbg('destroyAdmin', [
            'portfolio_id' => $portfolio->id,
            'user_id'      => $user->id,
            'isAdmin'      => $isAdmin,
        ]);

        if (!$isAdmin) {
            return $this->forbidden('Unauthorized. You do not have permission to delete portfolios.');
        }

        $this->deleteFiles($portfolio);
        $portfolio->images()->delete();
        $portfolio->delete();

        return $this->successResponse(null, 'Portfolio post deleted.');
    }

    /* ---------------- private helpers ---------------- */

    /** Debug logger. Does nothing when self::DEBUG is false. */
    private function dbg(string $step, array $context = []): void
    {
        if (!self::DEBUG) {
            return;
        }

        Log::info('[PORTFOLIO-DEBUG][' . $step . ']', $context);
    }

    private function serialize(Portfolio $p): array
    {
        return [
            'id'           => $p->id,
            'status'       => $p->status ?? Portfolio::STATUS_PUBLISHED,
            'image_count'  => $p->images->count(),
            'created_at'   => $p->created_at?->toIso8601String(),
            'published_at' => $p->published_at?->toIso8601String(),
            'technician'   => [
                'id'            => $p->technician?->id,
                'profile_photo' => $p->technician?->profile_photo,
                'area'          => $p->technician?->area,
                'rating'        => $p->technician?->rating,
                'verified'      => $p->technician?->verified,
                'user'          => [
                    'name'  => $p->technician?->user?->name,
                    'email' => $p->technician?->user?->email,
                ],
            ],
            'images' => $p->images
                ->filter(fn ($i) => !empty($i->image))
                ->map(fn ($i) => [
                    'id'  => $i->id,
                    'url' => url('storage/' . ltrim($i->image, '/')),
                ])->values(),
        ];
    }

    /** Saves one photo to the public disk. Throws if the disk write fails. */
    private function storeImage(UploadedFile $file): string
    {
        $path = $file->store('portfolios', 'public');

        if (!$path) {
            throw new \RuntimeException('Could not save the photo to storage.');
        }

        return $path;
    }

    private function removeFiles(array $paths): void
    {
        foreach (array_filter($paths) as $path) {
            if (Storage::disk('public')->exists($path)) {
                Storage::disk('public')->delete($path);
            }
        }
    }

    private function deleteFiles(Portfolio $p): void
    {
        $this->removeFiles($p->images->pluck('image')->all());
    }
}