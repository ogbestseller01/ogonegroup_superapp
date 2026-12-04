<?php

namespace App\Jobs;

use App\Models\Message;
use App\Models\Notification;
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
 * A chat message was sent: notify ONLY the receiver (customer or fundi).
 *   1. In-app row in `notifications`
 *   2. FCM push with pop-up
 */
class NotifyChatMessage implements ShouldQueue
{
    use Dispatchable, InteractsWithQueue, Queueable, SerializesModels;

    public int $tries   = 1;
    public int $timeout = 120;

    public function __construct(public int $messageId, public int $receiverId)
    {
    }

    public function handle(FcmService $fcm): void
    {
        $message  = Message::with('sender')->find($this->messageId);
        $receiver = User::with('roles')->find($this->receiverId); // PushRouting calls hasRole()

        if (!$message || !$message->sender || !$receiver || $message->is_deleted) {
            return;
        }

        $sender = $message->sender;

        // 1) in-app
        try {
            $body = match ($message->message_type) {
                'image' => '📷 Photo',
                'video' => '🎬 Video',
                'file'  => '📎 ' . ($message->file_name ?: 'File'),
                default => $message->is_encrypted ? '🔒 New message' : ($message->content ?: 'New message'),
            };

            Notification::create([
                'user_id' => $receiver->id,
                'title'   => "New message from {$sender->name}",
                'body'    => $body,
                'type'    => 'chat_message',
                'data'    => [
                    'conversation_id' => (string) $message->conversation_id,
                    'message_id'      => (string) $message->id,
                    'sender_id'       => (string) $sender->id,
                    'sender_name'     => (string) $sender->name,
                    'message_type'    => (string) $message->message_type,
                ],
                'is_read' => false,
            ]);
        } catch (Throwable $e) {
            Log::warning('Chat notification row error: ' . $e->getMessage());
        }

        // 2) push
        try {
            $pushed = $fcm->sendChatNotification($receiver, $sender, $message, $message->conversation_id);

            Log::info('Chat notification processed', [
                'message_id' => $message->id,
                'user_id'    => $receiver->id,
                'pushed'     => $pushed,
            ]);
        } catch (Throwable $e) {
            Log::warning('Chat FCM error: ' . $e->getMessage());
        }
    }
}