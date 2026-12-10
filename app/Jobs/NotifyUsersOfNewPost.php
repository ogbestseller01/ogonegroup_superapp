<?php

namespace App\Jobs;

use App\Models\Notification;
use App\Models\Post;
use App\Models\User;
use App\Services\FcmService;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Bus\Dispatchable;
use Illuminate\Queue\InteractsWithQueue;
use Illuminate\Queue\SerializesModels;
use Illuminate\Support\Facades\Log;
use Throwable;

/**
 * A technician published a new post: notify every active user except
 * ADMINISTRATOR / MANAGER (and except the author).
 *   1. In-app row in `notifications`
 *   2. FCM push; the badge = the user's real unread count (incl. this one)
 */
class NotifyUsersOfNewPost implements ShouldQueue
{
    use Dispatchable, InteractsWithQueue, Queueable, SerializesModels;

    public const EXCLUDED_ROLES = ['ADMINISTRATOR', 'MANAGER', 'FINANCE'];

    public const LOGIN_HINT = 'Log in to the app for more details.';

    public int $tries   = 1;
    public int $timeout = 900;

    public function __construct(public int $postId)
    {
    }

    public function handle(FcmService $fcm): void
    {
        $post = Post::with('technician.user')->find($this->postId);

        if (!$post || !$post->technician) {
            return;
        }

        $author = $post->technician->user;
        $name   = trim((string) ($author?->name ?? '')) ?: 'A fundi';

        $title = 'New post 📸';
        $body  = "{$name} shared a new post. " . self::LOGIN_HINT;
        $data  = [
            'post_id'       => $post->id,
            'technician_id' => $post->technician_id,
        ];

        $sent = 0;

        User::query()
            ->with('roles')                                   // PushRouting calls hasRole()
            ->where('is_active', true)
            ->where('status', 'active')
            ->when($author, fn ($q) => $q->where('id', '!=', $author->id))
            ->whereDoesntHave('roles', fn ($q) => $q->whereIn('name', self::EXCLUDED_ROLES))
            ->chunkById(200, function ($users) use ($fcm, $title, $body, $data, &$sent) {
                foreach ($users as $user) {
                    try {
                        // 1) in-app
                        $notification = Notification::create([
                            'user_id' => $user->id,
                            'title'   => $title,
                            'body'    => $body,
                            'type'    => 'new_post',
                            'data'    => $data,
                            'is_read' => false,
                        ]);

                        // 2) push (badge is computed AFTER the row exists)
                        $notification->setRelation('user', $user);
                        $fcm->sendFromNotification($notification);

                        $sent++;
                    } catch (Throwable $e) {
                        // One bad user must never stop the rest.
                        Log::warning('New-post notification failed', [
                            'post_id' => $this->postId,
                            'user_id' => $user->id,
                            'error'   => $e->getMessage(),
                        ]);
                    }
                }
            });

        Log::info('New-post notifications dispatched', ['post_id' => $this->postId, 'users' => $sent]);
    }
}