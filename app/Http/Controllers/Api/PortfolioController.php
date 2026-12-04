<?php

namespace App\Http\Controllers\Api;

use App\Models\Portfolio;
use App\Models\Technician;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;

class PortfolioController extends BaseApiController
{
    /**
     * GET /v3/portfolios
     * Admin list: paginated, searchable, filterable by technician and status.
     * Includes drafts.
     */
    public function index(Request $request)
    {
        $query = Portfolio::with(['technician.user', 'images']);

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

        $portfolio = Portfolio::create([
            'technician_id' => $technician->id,
            'status'        => Portfolio::STATUS_PUBLISHED,
            'published_at'  => now(),
        ]);

        foreach ($request->file('images') as $file) {
            $path = $file->store('portfolios', 'public');
            $portfolio->images()->create(['image' => $path]);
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

        if ($request->filled('delete_image_ids')) {
            $toDelete = $portfolio->images()
                ->whereIn('id', $request->input('delete_image_ids'))
                ->get();

            foreach ($toDelete as $img) {
                if (Storage::disk('public')->exists($img->image)) {
                    Storage::disk('public')->delete($img->image);
                }
                $img->delete();
            }
        }

        if ($request->hasFile('images')) {
            foreach ($request->file('images') as $file) {
                $path = $file->store('portfolios', 'public');
                $portfolio->images()->create(['image' => $path]);
            }
        }

        return $this->successResponse(
            $this->serialize($portfolio->fresh('images')),
            'Portfolio post updated successfully.'
        );
    }

    /**
     * PATCH /v3/portfolios/{id}/status   body: status = draft | published
     * Admin / Manager (or the owner) can publish or move a portfolio to draft.
     */
    public function setStatus(Request $request, $id)
    {
        $request->validate([
            'status' => 'required|in:' . Portfolio::STATUS_DRAFT . ',' . Portfolio::STATUS_PUBLISHED,
        ]);

        $portfolio = Portfolio::with(['images', 'technician.user'])->findOrFail($id);
        $user      = $request->user();

        $isOwner = $user->technician && $user->technician->id == $portfolio->technician_id;
        
        // FIXED: Check Spatie permissions to match React frontend `can('portfolios.edit')`
        $isAdmin = $user->hasAnyRole(['ADMINISTRATOR', 'MANAGER', 'ADMIN', 'SUPER_ADMIN']) 
                   || $user->can('portfolios.edit');

        if (!($isOwner || $isAdmin)) {
            return $this->forbidden('Unauthorized. You do not have permission to change status.');
        }

        $status = $request->input('status');

        if ($status === Portfolio::STATUS_PUBLISHED && $portfolio->images->isEmpty()) {
            return $this->errorResponse('A published portfolio needs at least one photo.', 422);
        }

        if ($status === Portfolio::STATUS_PUBLISHED && !$portfolio->published_at) {
            $portfolio->published_at = now();
        }
        $portfolio->status = $status;
        $portfolio->save();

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

    /* ---------------- private helpers ---------------- */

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

    private function deleteFiles(Portfolio $p): void
    {
        foreach ($p->images as $img) {
            if ($img->image && Storage::disk('public')->exists($img->image)) {
                Storage::disk('public')->delete($img->image);
            }
        }
    }
}