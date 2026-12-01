<?php

namespace App\Http\Controllers\Api;

use App\Models\User;
use App\Services\PushGateway;
use Illuminate\Http\Request;

/**
 * Internal endpoint: POST /api/v1/internal/push
 * Header: X-Internal-Key: <INTERNAL_PUSH_KEY>
 */
class PushGatewayController extends BaseApiController
{
    public function send(Request $request, PushGateway $gateway)
    {
        $expected = (string) config('services.internal.push_key');
        $given    = (string) $request->header('X-Internal-Key', '');

        if ($expected === '' || !hash_equals($expected, $given)) {
            return $this->unauthorized('Invalid internal key.');
        }

        $data = $request->validate([
            'target_user_id' => 'required|integer|exists:users,id',
            'title'          => 'required|string|max:255',
            'body'           => 'required|string|max:1000',
            'type'           => 'nullable|string|max:64',
            'deep_link'      => 'nullable|string|max:255',
            'data'           => 'nullable|array',
        ]);

        $user = User::find($data['target_user_id']);

        if (!$user) {
            return $this->notFound('User not found.');
        }

        $result = $gateway->toUser(
            $user,
            $data['title'],
            $data['body'],
            $data['type'] ?? 'general',
            $data['data'] ?? [],
            $data['deep_link'] ?? null
        );

        return $this->successResponse($result, 'Push dispatched.');
    }
}