<?php

namespace App\Http\Controllers\Api;

use App\Models\User;
use App\Models\UserSession;
use App\Services\SocialTokenVerifier;
use App\Traits\Auditable;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Str;

class SocialAuthController extends BaseApiController
{
    use Auditable;

    /**
     * POST /v1/auth/google
     * Body: { id_token: string, fcm_token?: string }
     */
    public function google(Request $request, SocialTokenVerifier $verifier): JsonResponse
    {
        $request->validate([
            'id_token'  => 'required|string',
            'fcm_token' => 'nullable|string|max:4096',
        ]);

        try {
            $info = $verifier->google($request->id_token);
        } catch (\Throwable $e) {
            $this->safeLog('warning', 'Google token rejected', [
                'error' => $e->getMessage(),
                'ip'    => $request->ip(),
            ]);
            return $this->unauthorized('Invalid Google token.');
        }

        return $this->loginOrRegister(
            $request,
            providerColumn: 'google_id',
            providerId:     $info['sub'],
            email:          $info['email'] ?? null,
            emailVerified:  (bool) ($info['email_verified'] ?? false),
            name:           $info['name'] ?? 'Google User',
            provider:       'google'
        );
    }

    /**
     * POST /v1/auth/apple
     * Body: { identity_token: string, nonce?: string, name?: string, fcm_token?: string }
     */
    public function apple(Request $request, SocialTokenVerifier $verifier): JsonResponse
    {
        $request->validate([
            'identity_token' => 'required|string',
            'nonce'          => 'nullable|string|max:255',
            'name'           => 'nullable|string|max:255',
            'fcm_token'      => 'nullable|string|max:4096',
        ]);

        try {
            $info = $verifier->apple($request->identity_token, $request->nonce);
        } catch (\Throwable $e) {
            $this->safeLog('warning', 'Apple token rejected', [
                'error' => $e->getMessage(),
                'ip'    => $request->ip(),
            ]);
            return $this->unauthorized('Invalid Apple token.');
        }

        $name = trim((string) $request->input('name'));
        if ($name === '') {
            $name = $info['name'] ?? 'Apple User';
        }

        return $this->loginOrRegister(
            $request,
            providerColumn: 'apple_id',
            providerId:     $info['sub'],
            email:          $info['email'] ?? null,
            emailVerified:  (bool) ($info['email_verified'] ?? false),
            name:           $name,
            provider:       'apple'
        );
    }

    // ─────────────────────────────────────────────────────────────
    // Shared pipeline
    // ─────────────────────────────────────────────────────────────

    private function loginOrRegister(
        Request $request,
        string $providerColumn,
        string $providerId,
        ?string $email,
        bool $emailVerified,
        string $name,
        string $provider
    ): JsonResponse {
        try {
            DB::beginTransaction();

            $isNew = false;

            // 1) Prefer stable provider ID
            $user = User::where($providerColumn, $providerId)->first();

            // 2) Link existing account by verified email
            if (!$user && $email && $emailVerified) {
                $user = User::where('email', $email)->first();
                if ($user) {
                    $user->forceFill([$providerColumn => $providerId])->save();
                }
            }

            // 3) Create new customer
            if (!$user) {
                $isNew = true;

                $user = new User();
                $user->forceFill([
                    'name'              => $name,
                    'email'             => $email,
                    $providerColumn     => $providerId,
                    'password'          => Hash::make(Str::random(40)),
                    'email_verified_at' => ($email && $emailVerified) ? now() : null,
                    'status'            => 'active',
                    'is_active'         => true,
                    'locale'            => 'en',
                ])->save();

                $user->assignRole('CUSTOMER');

                $this->logAudit(
                    "register_{$provider}",
                    'auth',
                    $user->id,
                    "Customer registered via {$provider}"
                );
            }

            // Fundi must stay pending until admin approval
            if ($user->hasRole('FUNDI')) {
                DB::commit();
                if (!$user->is_active || $user->status !== 'active') {
                    return $this->forbidden('Your technician account requires admin approval.');
                }
            } else {
                // Block suspended accounts
                if (in_array($user->status, ['suspended', 'deactivated', 'banned'], true)) {
                    DB::commit();
                    return $this->forbidden('Account is not active.');
                }

                // Activate pending customers
                if (!$user->is_active || $user->status !== 'active') {
                    $user->forceFill(['status' => 'active', 'is_active' => true])->save();
                }

                if (!$user->email_verified_at && $email && $emailVerified) {
                    $user->forceFill(['email_verified_at' => now()])->save();
                }

                DB::commit();
            }

            // Issue token + session
            $token = $user->createToken('auth_token', ['*'], now()->addDays(30))->plainTextToken;
            $this->createSession($user, $request, $token);

            $user->forceFill([
                'last_login_at' => now(),
                'last_login_ip' => $request->ip(),
            ]);

            if ($request->filled('fcm_token')) {
                $user->fcm_device_token = $request->fcm_token;
            }

            $user->save();

            $this->logAudit("login_{$provider}", 'auth', $user->id, "Logged in via {$provider}");

            return $this->successResponse([
                'user'        => $user->only(['id', 'name', 'email', 'phone', 'locale', 'fcm_device_token']),
                'roles'       => $user->getRoleNames(),
                'token'       => $token,
                'is_new_user' => $isNew,
            ], ucfirst($provider) . ' login successful.');

        } catch (\Throwable $e) {
            DB::rollBack();

            $this->safeLog('error', "{$provider} login failed", [
                'error' => $e->getMessage(),
                'ip'    => $request->ip(),
            ]);

            return $this->serverError(ucfirst($provider) . ' sign-in failed. Please try again.');
        }
    }

    private function createSession(User $user, Request $request, string $token): void
    {
        $tokenId = explode('|', $token)[0] ?? null;
        if (!$tokenId) {
            return;
        }

        UserSession::create([
            'user_id'       => $user->id,
            'token'         => $tokenId,
            'ip_address'    => $request->ip(),
            'user_agent'    => $request->userAgent(),
            'device_name'   => str_contains((string) $request->userAgent(), 'Dart')
                ? 'Mobile App'
                : 'Unknown',
            'last_activity' => now(),
            'expires_at'    => now()->addDays(30),
            'is_active'     => true,
        ]);
    }

    protected function safeLog(string $level, string $message, array $context = []): void
    {
        try {
            Log::{$level}($message, $context);
        } catch (\Throwable $ignored) {
            // never let logging break the response
        }
    }
}