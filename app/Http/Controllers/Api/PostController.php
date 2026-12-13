<?php

namespace App\Http\Controllers\Api;

use App\Jobs\NotifyUsersOfNewPost;
use App\Models\Post;
use App\Traits\Auditable;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Storage;

class PostController extends BaseApiController
{
    use Auditable;

    private const MAX_IMAGES = 10;

    /** Public feed: published posts only. */
    public function index(Request $request)
    {
        $query = Post::published()
            ->with('technician.user')
            ->withCount(['comments', 'likes'])
            ->orderBy('published_at', 'desc')
            ->orderBy('created_at', 'desc');

        if ($request->filled('technician_id')) {
            $query->where('technician_id', $request->technician_id);
        }

        $posts = $query->paginate(15);
        $posts->getCollection()->transform(fn ($post) => $this->withUrls($post));

        return $this->successResponse($posts);
    }

    public function show(Request $request, $id)
    {
        $post = Post::with(['technician.user', 'comments.user', 'likes.user'])
            ->withCount(['comments', 'likes'])
            ->findOrFail($id);

        // Drafts are visible only to their owner and admins/managers.
        if (!$post->isPublished() && !$this->canManage(auth('sanctum')->user(), $post)) {
            return $this->errorResponse('Post not found.', 404);
        }

        return $this->successResponse($this->withUrls($post));
    }

    public function store(Request $request)
    {
        $technician = $request->user()->technician;
        if (!$technician) {
            return $this->forbidden('Only technicians can create posts.');
        }

        $request->validate([
            'images'   => 'nullable|array|max:' . self::MAX_IMAGES,
            'images.*' => 'image|mimes:jpg,jpeg,png,webp|max:5120',
            'status'   => 'nullable|in:' . Post::STATUS_DRAFT . ',' . Post::STATUS_PUBLISHED,
        ]);

        $status = $request->input('status', Post::STATUS_PUBLISHED);
        $paths  = $this->storeImages($request);

        // A draft may be saved without photos; a published post may not.
        if ($status === Post::STATUS_PUBLISHED && empty($paths)) {
            return $this->errorResponse('Add at least one photo.', 422);
        }

        $post = new Post();
        $post->technician_id = $technician->id;
        $post->images        = $paths;
        $post->status        = $status;
        $post->published_at  = $status === Post::STATUS_PUBLISHED ? now() : null;
        $post->save();

        $this->logAudit(
            'create_post',
            'blog',
            $post->id,
            $status === Post::STATUS_DRAFT ? 'Technician saved a draft post' : 'Technician created a new media post'
        );

        if ($post->isPublished()) {
            $this->notifyPublished($post);
        }

        $post->load('technician.user');

        return $this->created(
            $this->withUrls($post),
            $status === Post::STATUS_DRAFT ? 'Draft saved.' : 'Post created successfully.'
        );
    }

    public function update(Request $request, $id)
    {
        $post = Post::findOrFail($id);

        if (!$this->canManage($request->user(), $post)) {
            return $this->forbidden('Unauthorized.');
        }

        $request->validate([
            'images'         => 'nullable|array|max:' . self::MAX_IMAGES,
            'images.*'       => 'image|mimes:jpg,jpeg,png,webp|max:5120',
            'keep_images'    => 'nullable|array',
            'keep_images.*'  => 'string',
            'images_managed' => 'nullable|boolean',
            'status'         => 'nullable|in:' . Post::STATUS_DRAFT . ',' . Post::STATUS_PUBLISHED,
        ]);

        // ── Images ─────────────────────────────────────────────
        $current    = is_array($post->images) ? $post->images : [];
        $hasUploads = $request->hasFile('images');
        $isManaged  = $request->boolean('images_managed');
        $toDelete   = [];

        if ($isManaged || $hasUploads) {
            if ($isManaged) {
                $requested = array_map(
                    fn ($p) => $this->normalizeStoragePath((string) $p),
                    (array) $request->input('keep_images', [])
                );
                $keep = array_values(array_intersect($current, $requested));
            } else {
                $keep = $current;
            }

            $incoming = $hasUploads ? count($request->file('images')) : 0;
            if (count($keep) + $incoming > self::MAX_IMAGES) {
                return $this->errorResponse('A post can have at most ' . self::MAX_IMAGES . ' images.', 422);
            }

            $newPaths     = $this->storeImages($request);
            $toDelete     = array_values(array_diff($current, $keep));
            $post->images = array_merge($keep, $newPaths);
        }

        // ── Status ─────────────────────────────────────────────
        $status = $request->input('status', $post->status);

        // Only a published post must have at least one photo.
        if ($status === Post::STATUS_PUBLISHED && empty($post->images)) {
            return $this->errorResponse('A published post needs at least one photo.', 422);
        }

        $shouldNotify = false;
        if ($status === Post::STATUS_PUBLISHED && !$post->published_at) {
            // First time this post goes public.
            $post->published_at = now();
            $shouldNotify = true;
        }
        $post->status = $status;

        $post->save();

        foreach ($toDelete as $path) {
            $this->deleteFile($path);
        }

        if ($shouldNotify) {
            $this->notifyPublished($post);
        }

        return $this->successResponse($this->withUrls($post->fresh()), 'Post updated.');
    }

    public function destroy(Request $request, $id)
    {
        $post = Post::findOrFail($id);

        if (!$this->canManage($request->user(), $post)) {
            return $this->forbidden('Unauthorized.');
        }

        // Files are removed by the Post model's deleting hook.
        $post->delete();
        $this->logAudit('delete_post', 'blog', $id, "Post #{$id} deleted");

        return $this->successResponse(null, 'Post deleted.');
    }

    /** Technician: own posts. Published only by default; ?status=draft or ?status=all to override. */
    public function myPosts(Request $request)
    {
        $technician = $request->user()->technician;
        if (!$technician) {
            return $this->forbidden('Only technicians can view their own posts.');
        }

        $status = $request->query('status', Post::STATUS_PUBLISHED);

        // SPEED: comments and likes (with their users) are loaded only when the app
        // asks for them (_fields). With no _fields this loads exactly what it loaded before.
        $with = ['technician.user'];
        if ($this->wantsField('comments')) {
            $with[] = 'comments.user';
        }
        if ($this->wantsField('likes')) {
            $with[] = 'likes.user';
        }

        $query = Post::with($with)
            ->withCount(['comments', 'likes'])
            ->where('technician_id', $technician->id)
            ->orderBy('created_at', 'desc');

        if (in_array($status, [Post::STATUS_DRAFT, Post::STATUS_PUBLISHED], true)) {
            $query->where('status', $status);
        }

        $posts = $query->get()->map(fn ($post) => $this->withUrls($post));

        return $this->successResponse($posts);
    }

    /** Admin/Manager: all posts incl. drafts (route: v5/admin/posts/all). Optional ?status= & ?per_page= */
    public function allWithDetails(Request $request)
    {
        if (!$request->user()->hasAnyRole(['ADMINISTRATOR', 'MANAGER'])) {
            return $this->forbidden('Unauthorized.');
        }

        $query = Post::with(['technician.user'])
            ->withCount(['comments', 'likes'])
            ->orderBy('created_at', 'desc');

        if (in_array($request->query('status'), [Post::STATUS_DRAFT, Post::STATUS_PUBLISHED], true)) {
            $query->where('status', $request->query('status'));
        }

        $perPage = max(1, min((int) $request->query('per_page', 30), 100));

        $posts = $query->paginate($perPage);
        $posts->getCollection()->transform(fn ($post) => $this->withUrls($post));

        return $this->successResponse($posts);
    }

    // ── Helpers ────────────────────────────────────────────────

    private function canManage($user, Post $post): bool
    {
        if (!$user) {
            return false;
        }
        $isOwner = $user->technician && $user->technician->id == $post->technician_id;
        return $isOwner || $user->hasAnyRole(['ADMINISTRATOR', 'MANAGER']);
    }

    /**
     * Notify everyone except ADMINISTRATOR / MANAGER (in-app + push with badge).
     * Runs after the response is sent, so the technician never waits for it.
     */
    private function notifyPublished(Post $post): void
    {
        try {
            NotifyUsersOfNewPost::dispatch($post->id)->afterResponse();
        } catch (\Throwable $e) {
            Log::warning('Could not dispatch new-post notifications', [
                'post_id' => $post->id,
                'error'   => $e->getMessage(),
            ]);
        }
    }

    private function withUrls(Post $post): Post
    {
        $post->image_urls = $post->image_urls;
        return $post;
    }

    private function storeImages(Request $request): array
    {
        $paths = [];
        if ($request->hasFile('images')) {
            foreach ($request->file('images') as $file) {
                if ($file->isValid()) {
                    $paths[] = $file->store('posts', 'public');
                }
            }
        }
        return $paths;
    }

    private function deleteFile(?string $path): void
    {
        if ($path && Storage::disk('public')->exists($path)) {
            Storage::disk('public')->delete($path);
        }
    }

    private function normalizeStoragePath(string $value): string
    {
        $marker = '/storage/';
        $pos    = strpos($value, $marker);
        $path   = $pos === false ? $value : substr($value, $pos + strlen($marker));
        return ltrim($path, '/');
    }
}