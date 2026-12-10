<?php

namespace App\Jobs;

use App\Models\Message;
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
 * A chat message was sent: show a pop-up to ONLY the receiver
 * (customer or fundi). Pop-up only: no in-app notification row.
 * The pop-up text never contains the message; it tells the user
 * to log in to the app for more details.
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
        try {
            $message  = Message::with('sender')->find($this->messageId);
            $receiver = User::with('roles')->find($this->receiverId); // PushRouting calls hasRole()

            if (!$message || !$message->sender || !$receiver || $message->is_deleted) {
                return;
            }

            // Never notify the sender about their own message.
            if ((int) $message->sender_id === (int) $receiver->id) {
                return;
            }

            $pushed = $fcm->sendChatNotification(
                $receiver,
                $message->sender,
                $message,
                $message->conversation_id
            );

            Log::info('Chat pop-up processed', [
                'message_id' => $message->id,
                'user_id'    => $receiver->id,
                'pushed'     => $pushed,
            ]);
        } catch (Throwable $e) {
            Log::warning('Chat pop-up failed', [
                'message_id' => $this->messageId,
                'error'      => $e->getMessage(),
            ]);
        }
    }
}