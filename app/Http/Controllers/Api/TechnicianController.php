<?php

namespace App\Http\Controllers\Api;

use App\Mail\OtpMail;
use App\Models\FailedLoginAttempt;
use App\Models\Otp;
use App\Models\RegistrationDraft;
use App\Models\ServiceRequest;
use App\Models\Technician;
use App\Models\TechnicianPaymentAccount;
use App\Models\User;
use App\Services\ApprovalNotificationService;
use App\Services\FundiRegistrationNotifier;
use App\Services\GeocodingService;
use App\Services\OtpDeliveryService;
use App\Services\PushGateway;
use App\Services\SmsNotificationService;
use App\Services\UnlockNotificationService;
use App\Traits\Auditable;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\SoftDeletes;
use Illuminate\Database\QueryException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Arr;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Spatie\Permission\Models\Role;

class TechnicianController extends BaseApiController
{
    use Auditable;

    /** Face check: actions (order is randomised) and timing. */
    private const FACE_ACTIONS     = ['left', 'right', 'blink'];
    private const FACE_TTL_SECONDS = 120;
    private const FACE_MIN_SECONDS = 4;

    // ═══════════════════════════════════════════════════════
    // STEP 1 (pre-check): account fields only, saves nothing.
    // Lets the app stop on the first screen when the phone or
    // email is already used.
    // ═══════════════════════════════════════════════════════
    public function checkAccount(Request $request): JsonResponse
    {
        $this->normalizeAccountInput($request);

        $data = $request->validate($this->accountRules());

        if ($message = $this->accountConflictMessage($data['phone'], $data['email'] ?? null)) {
            return $this->errorResponse($message, 422);
        }

        return $this->successResponse(null, 'Account details are available.');
    }

    // ═══════════════════════════════════════════════════════
    // STEP 1 — create draft + send OTP (NO User row)
    // ═══════════════════════════════════════════════════════
    public function registerStep1(
        Request $request,
        OtpDeliveryService $otpDelivery,
        GeocodingService $geocoder
    ) {
        $this->normalizeAccountInput($request);

        $data = $request->validate($this->accountRules() + [
            'profile_photo'    => 'nullable|image|mimes:jpg,jpeg,png,webp|max:2048',
            'fcm_device_token' => 'nullable|string|max:4096',

            'area'             => 'required|string|max:255',
            'latitude'         => 'nullable|numeric|between:-90,90',
            'longitude'        => 'nullable|numeric|between:-180,180',

            'service_ids'      => 'required|array|min:1',
            'service_ids.*'    => 'integer|exists:services,id',
        ]);

        $email = $data['email'] ?? null;

        if ($message = $this->accountConflictMessage($data['phone'], $email)) {
            return $this->errorResponse($message, 422);
        }

        $coords = $this->validateAndGeocodeArea(
            $data['area'],
            isset($data['latitude'])  ? (float) $data['latitude']  : null,
            isset($data['longitude']) ? (float) $data['longitude'] : null,
            $geocoder
        );

        $serviceIds = collect($data['service_ids'])
            ->map(fn ($id) => (int) $id)
            ->unique()
            ->values()
            ->all();

        $fcmToken  = filled($data['fcm_device_token'] ?? null) ? $data['fcm_device_token'] : null;
        $photoPath = null;

        try {
            RegistrationDraft::discardFor($data['phone'], $email);

            if ($request->hasFile('profile_photo')) {
                $photoPath = $request->file('profile_photo')->store('technician_drafts', 'public') ?: null;
            }

            $plainOtp = Otp::generateOtp();

            [$draft, $otp] = DB::transaction(function () use (
                $data, $email, $fcmToken, $photoPath, $coords, $serviceIds, $plainOtp, $request
            ) {
                $draft = RegistrationDraft::create([
                    'name'              => $data['name'],
                    'email'             => $email,
                    'password'          => Hash::make($data['password']),
                    'phone'             => $data['phone'],
                    'fcm_device_token'  => $fcmToken,
                    'locale'            => 'en',
                    'profile_photo'     => $photoPath,
                    'registration_step' => 1,

                    'area'        => $data['area'],
                    'latitude'    => $coords['lat'],
                    'longitude'   => $coords['lng'],
                    'service_ids' => $serviceIds,
                ]);

                return [$draft, $this->createVerificationOtpForDraft($draft, $plainOtp, $request)];
            });
        } catch (\Throwable $e) {
            if ($photoPath) {
                Storage::disk('public')->delete($photoPath);
            }

            Log::error('Technician draft step 1 failed', [
                'error' => $e->getMessage(),
                'at'    => $e->getFile() . ':' . $e->getLine(),
            ]);

            return $this->serverError(
                config('app.debug')
                    ? 'Step 1 failed: ' . $e->getMessage()
                    : 'Step 1 failed. Please try again.'
            );
        }

        $delivery = $this->deliverVerificationOtpForDraft($draft, $otp, $plainOtp, $otpDelivery);

        return $this->successResponse([
            'draft_id'            => $draft->id,
            'step'                => 1,
            'identifier'          => $draft->phone,
            'otp_sent'            => $delivery['success'],
            'otp_status'          => $delivery['status'],
            'otp_channel'         => $delivery['primary_channel'],
            'sent_to'             => $delivery['primary_sent_to'],
            'otp_sent_sms'        => $delivery['sms_sent'],
            'otp_sent_email'      => $delivery['email_sent'],
            'otp_failed_channels' => $delivery['failed_channels'],
            'fcm_stored'          => !empty($fcmToken),
            'area'                => $draft->area,
            'latitude'            => $draft->latitude,
            'longitude'           => $draft->longitude,
            'service_ids'         => $draft->service_ids,
        ], $delivery['message']);
    }

    // ═══════════════════════════════════════════════════════
    // VERIFY OTP
    // ═══════════════════════════════════════════════════════
    public function verifyDraftOtp(Request $request): JsonResponse
    {
        $data = $request->validate([
            'identifier'       => 'required|string|max:255',
            'otp'              => 'required|digits:6',
            'draft_id'         => 'nullable|integer',
            'fcm_device_token' => 'nullable|string|max:512',
        ]);

        $draft = $this->resolveDraft($data['identifier'], $data['draft_id'] ?? null);

        if (!$draft) {
            return $this->errorResponse('Registration session not found.', 404);
        }
        if (!$draft->canProceed()) {
            return $this->errorResponse('Registration session expired or already submitted.', 422);
        }

        $otp = Otp::query()
            ->where('type', Otp::TYPE_EMAIL_VERIFICATION)
            ->where('phone', $draft->phone)
            ->latest()
            ->first();

        if (!$otp || !$otp->isValid()) {
            return $this->errorResponse('Code expired. Please request a new one.', 422);
        }
        if (!Hash::check($data['otp'], $otp->otp)) {
            $otp->recordFailedAttempt();
            return $this->errorResponse('Invalid code.', 422);
        }

        $otp->markAsUsed();

        $draft->otp_verified_at ??= now();
        if (!empty($data['fcm_device_token'])) {
            $draft->fcm_device_token = $data['fcm_device_token'];
        }
        $draft->save();

        return $this->issueDraftToken($draft, 'Verified. Continue with your registration.');
    }

    // ═══════════════════════════════════════════════════════
    // RESEND OTP
    // ═══════════════════════════════════════════════════════
    public function resendDraftOtp(Request $request, OtpDeliveryService $otpDelivery): JsonResponse
    {
        $data = $request->validate([
            'identifier' => 'required|string|max:255',
            'draft_id'   => 'nullable|integer',
        ]);

        $draft = $this->resolveDraft($data['identifier'], $data['draft_id'] ?? null);

        if (!$draft) {
            return $this->errorResponse('Registration session not found.', 404);
        }
        if (!$draft->canProceed()) {
            return $this->errorResponse('Registration session expired or already submitted.', 422);
        }

        $last = Otp::where('type', Otp::TYPE_EMAIL_VERIFICATION)
            ->where('phone', $draft->phone)
            ->latest()
            ->first();

        if ($last && $last->created_at && $last->created_at->gt(now()->subSeconds(60))) {
            return $this->errorResponse('Please wait a minute before requesting another code.', 429);
        }

        $plainOtp = Otp::generateOtp();
        $otp      = $this->createVerificationOtpForDraft($draft, $plainOtp, $request);
        $delivery = $this->deliverVerificationOtpForDraft($draft, $otp, $plainOtp, $otpDelivery);

        if (!$delivery['success']) {
            return $this->errorResponse($delivery['message'], 502);
        }

        return $this->successResponse([
            'draft_id'            => $draft->id,
            'otp_sent'            => $delivery['success'],
            'otp_status'          => $delivery['status'],
            'otp_channel'         => $delivery['primary_channel'],
            'sent_to'             => $delivery['primary_sent_to'],
            'otp_sent_sms'        => $delivery['sms_sent'],
            'otp_sent_email'      => $delivery['email_sent'],
            'otp_failed_channels' => $delivery['failed_channels'],
        ], $delivery['message']);
    }

    // ═══════════════════════════════════════════════════════
    // STEP 2 — Identity
    // ═══════════════════════════════════════════════════════
    public function registerStep2(Request $request)
    {
        $draft = $this->draftOrFail($request);

        abort_if($draft->registration_step < 1, 422, 'Complete step 1 first.');

        $request->merge([
            'nida' => preg_replace('/\D+/', '', (string) $request->input('nida', '')),
        ]);

        $nidaRule = match ($request->input('id_document_type')) {
            'nida'     => 'digits:20',
            'voter_id' => 'digits:12',
            default    => 'digits_between:10,20',
        };

        $request->validate([
            'id_document_type'  => 'required|in:nida,drivers_license,voter_id',
            'id_document_image' => 'nullable|image|mimes:jpg,jpeg,png,webp|max:5120',
            'nida'              => [
                'required', $nidaRule,
                function ($attr, $value, $fail) {
                    if (Technician::withTrashed()->where('nida_hash', Technician::nidaHash($value))->exists()) {
                        $fail('This ID number has already been registered.');
                    }
                },
            ],
        ]);

        $update = [
            'nida'              => $request->nida,
            'id_document_type'  => $request->id_document_type,
            'registration_step' => max((int) $draft->registration_step, 2),
        ];

        if ($request->hasFile('id_document_image')) {
            if ($draft->id_document_image && Storage::disk('public')->exists($draft->id_document_image)) {
                Storage::disk('public')->delete($draft->id_document_image);
            }
            $update['id_document_image'] = $request->file('id_document_image')
                ->store('technician_drafts', 'public');
        }

        $draft->update($update);

        return $this->successResponse(['step' => 2], 'Identity saved. Proceed to fingerprint capture.');
    }

    // ═══════════════════════════════════════════════════════
    // STEP 3 — Thumb photo (left or right)
    // ═══════════════════════════════════════════════════════
    public function registerStep3(Request $request)
    {
        $draft = $this->draftOrFail($request);

        abort_if($draft->registration_step < 2, 422, 'Complete identity verification first.');
        $this->limitBiometric("thumb:{$draft->id}", 10);

        $data = $request->validate([
            'hand'      => 'required|in:left,right',
            'device_id' => ['required', 'string', 'max:100', 'regex:/^[A-Za-z0-9._:-]+$/'],
            'thumb'     => 'required|image|mimes:jpg,jpeg|max:1024|dimensions:min_width=300,min_height=300',
        ]);

        $draft->update([
            'fingerprint_data' => implode('|', [
                'method=camera_thumb_photo',
                'hand=' . $data['hand'],
                'device=' . $data['device_id'],
                'captured_at=' . now()->toIso8601String(),
            ]),
            'fingerprint_image'       => $this->fileToBase64($request->file('thumb')),
            'fingerprint_hand'        => $data['hand'],
            'fingerprint_captured_at' => now(),
            'fingerprint_enrolled'    => true,
            'registration_step'       => max((int) $draft->registration_step, 3),
        ]);

        return $this->successResponse(['step' => 3], 'Fingerprint captured. Proceed to face capture.');
    }

    // ═══════════════════════════════════════════════════════
    // STEP 4a — Face: random challenge (single use)
    // ═══════════════════════════════════════════════════════
    public function registerStep4Challenge(Request $request)
    {
        $draft = $this->draftOrFail($request);

        abort_if($draft->registration_step < 3, 422, 'Complete fingerprint capture first.');
        $this->limitBiometric("face-challenge:{$draft->id}", 6);

        $challenge = [
            'id'        => (string) Str::uuid(),
            'steps'     => array_values(Arr::shuffle(self::FACE_ACTIONS)),
            'issued_at' => now()->timestamp,
        ];

        Cache::put("liveness:{$draft->id}", $challenge, self::FACE_TTL_SECONDS);

        return $this->successResponse([
            'challenge_id' => $challenge['id'],
            'steps'        => $challenge['steps'],
            'expires_in'   => self::FACE_TTL_SECONDS,
        ]);
    }

    // ═══════════════════════════════════════════════════════
    // STEP 4b — Face: selfie + one frame per action
    // ═══════════════════════════════════════════════════════
    public function registerStep4(Request $request)
    {
        $draft = $this->draftOrFail($request);

        abort_if($draft->registration_step < 3, 422, 'Complete fingerprint capture first.');

        $image = 'required|image|mimes:jpg,jpeg|max:1024|dimensions:min_width=240,min_height=240';

        $request->validate([
            'challenge_id' => 'required|uuid',
            'selfie'       => $image,
            'frames'       => 'required|array|size:' . count(self::FACE_ACTIONS),
            'frames.*'     => $image,
        ]);

        $challenge = Cache::pull("liveness:{$draft->id}");

        if (!$challenge || !hash_equals($challenge['id'], (string) $request->input('challenge_id'))) {
            return $this->errorResponse('Face check expired. Please try again.', 422);
        }
        if (now()->timestamp - $challenge['issued_at'] < self::FACE_MIN_SECONDS) {
            return $this->errorResponse('Face check was too fast. Please try again.', 422);
        }

        $selfie = $request->file('selfie');
        $frames = $request->file('frames');
        ksort($frames);
        $frames = array_values($frames);

        $hashes = array_map(
            fn (UploadedFile $f) => hash_file('sha256', $f->getRealPath()),
            [...$frames, $selfie]
        );
        if (count(array_unique($hashes)) !== count($hashes)) {
            return $this->errorResponse('Repeated images detected. Please try again.', 422);
        }

        $evidence = [];
        foreach ($challenge['steps'] as $i => $action) {
            $evidence[] = ['action' => $action, 'image' => $this->fileToBase64($frames[$i])];
        }

        $draft->update([
            'face_data'         => $this->fileToBase64($selfie),
            'face_liveness'     => json_encode($evidence),
            'face_captured_at'  => now(),
            'face_enrolled'     => true,
            'registration_step' => max((int) $draft->registration_step, 4),
        ]);

        return $this->successResponse(['step' => 4], 'Face captured. Proceed to emergency contact.');
    }

    // ═══════════════════════════════════════════════════════
    // STEP 5 — Next of kin
    // ═══════════════════════════════════════════════════════
    public function registerStep5(Request $request)
    {
        $draft = $this->draftOrFail($request);

        abort_if($draft->registration_step < 4, 422, 'Complete face capture first.');

        $request->merge([
            'next_of_kin_phone' => $this->normalizePhone((string) $request->input('next_of_kin_phone', '')),
        ]);

        $request->validate([
            'next_of_kin_name'         => 'required|string|max:255',
            'next_of_kin_phone'        => [
                'required', 'string',
                function ($attr, $value, $fail) {
                    if (!$this->isValidPhone($value)) {
                        $fail('Enter a valid next-of-kin phone number.');
                    }
                },
            ],
            'next_of_kin_relationship' => 'required|string|max:100',
        ]);

        $draft->update([
            'next_of_kin_name'         => $request->next_of_kin_name,
            'next_of_kin_phone'        => $request->next_of_kin_phone,
            'next_of_kin_relationship' => $request->next_of_kin_relationship,
            'registration_step'        => max((int) $draft->registration_step, 5),
        ]);

        return $this->successResponse(['step' => 5], 'Emergency contact saved. Proceed to review & submit.');
    }

    // ═══════════════════════════════════════════════════════
    // STEP 6 — Creates User + Technician + services atomically
    // ═══════════════════════════════════════════════════════
    public function registerStep6(Request $request)
    {
        $draft = $this->draftOrFail($request);

        $request->validate(['fcm_device_token' => 'nullable|string|max:4096']);

        $fcmToken = filled($request->input('fcm_device_token'))
            ? $request->input('fcm_device_token')
            : $draft->fcm_device_token;

        if ($draft->registration_step < 5 || empty($draft->nida) || empty($draft->id_document_type)) {
            return $this->errorResponse('Please complete all registration steps before submitting.', 422);
        }
        if (!$draft->hasCompletedLocation()) {
            return $this->errorResponse('Service area, latitude and longitude are required. Please update step 1.', 422);
        }
        if (!$draft->hasCompletedServices()) {
            return $this->errorResponse('Select at least one service you offer. Please update step 1.', 422);
        }
        if (!$draft->hasCompletedBiometrics()) {
            return $this->errorResponse('Biometrics incomplete. Please complete fingerprint and face capture.', 422);
        }
        if (!$draft->hasCompletedNextOfKin()) {
            return $this->errorResponse('Next of kin details are required.', 422);
        }

        if ($conflict = $this->findUserByPhone($draft->phone)) {
            return $this->errorResponse($this->phoneConflictMessage($conflict), 422);
        }
        if ($draft->email && ($conflict = $this->findUserByEmail($draft->email))) {
            return $this->errorResponse($this->emailConflictMessage($conflict), 422);
        }
        if (Technician::withTrashed()->where('nida_hash', Technician::nidaHash($draft->nida))->exists()) {
            return $this->errorResponse('This ID number has already been registered.', 422);
        }

        DB::beginTransaction();
        try {
            $fundiRole = Role::where('name', 'FUNDI')->where('guard_name', 'web')->first();
            if (!$fundiRole) {
                throw new \RuntimeException('The FUNDI role is missing.');
            }

            $user = new User();
            $user->forceFill([
                'name'              => $draft->name,
                'email'             => $draft->email,
                'password'          => $draft->password,
                'phone'             => $draft->phone,
                'status'            => 'pending',
                'is_active'         => false,
                'locale'            => $draft->locale ?: 'en',
                'fcm_device_token'  => $fcmToken,
                'email_verified_at' => null,
                'phone_verified_at' => $draft->otp_verified_at ?? now(),
            ])->save();

            $user->assignRole($fundiRole);

            $technician = Technician::create([
                'user_id'                  => $user->id,
                'profile_photo'            => $draft->profile_photo,
                'nida'                     => $draft->nida,
                'id_document_type'         => $draft->id_document_type,
                'id_document_image'        => $draft->id_document_image,
                'fingerprint_data'         => $draft->fingerprint_data,
                'fingerprint_enrolled'     => true,
                'face_data'                => $draft->face_data,
                'face_enrolled'            => true,
                'fingerprint_image'        => $draft->fingerprint_image,
                'fingerprint_hand'         => $draft->fingerprint_hand,
                'fingerprint_captured_at'  => $draft->fingerprint_captured_at,
                'face_liveness'            => $draft->face_liveness,
                'face_captured_at'         => $draft->face_captured_at,
                'next_of_kin_name'         => $draft->next_of_kin_name,
                'next_of_kin_phone'        => $draft->next_of_kin_phone,
                'next_of_kin_relationship' => $draft->next_of_kin_relationship,
                'registration_step'        => 6,
                'registration_completed'   => true,
                'verified'                 => false,
                'verification_status'      => 'pending',
                'area'                     => $draft->area,
                'latitude'                 => $draft->latitude,
                'longitude'                => $draft->longitude,
                'is_online'                => false,
            ]);

            $technician->services()->sync($draft->service_ids);

            $hasPaymentAccount = TechnicianPaymentAccount::attachDraftToTechnician($draft->id, $technician->id);

            $draft->tokens()->delete();
            $draft->forceDelete();

            DB::commit();
        } catch (\Throwable $e) {
            DB::rollBack();

            Log::error('Submit registration failed', [
                'draft_id' => $draft->id,
                'error'    => $e->getMessage(),
                'at'       => $e->getFile() . ':' . $e->getLine(),
            ]);

            if ($e instanceof QueryException && str_contains($e->getMessage(), 'Duplicate entry')) {
                $msg = $e->getMessage();
                return match (true) {
                    str_contains($msg, 'nida_hash') => $this->errorResponse('This ID number has already been registered.', 422),
                    str_contains($msg, 'phone')     => $this->errorResponse('This phone number is already registered. Please log in or use a different number.', 422),
                    str_contains($msg, 'email')     => $this->errorResponse('This email is already registered. Please log in or use a different email.', 422),
                    default                         => $this->errorResponse('This registration already exists.', 422),
                };
            }

            return $this->serverError(
                config('app.debug')
                    ? 'Submission failed: ' . $e->getMessage()
                    : 'Submission failed. Please try again.'
            );
        }

        try {
            $this->logAudit('register_step6', 'technician', $technician->id, 'Registration submitted for admin approval');
        } catch (\Throwable $e) {
            Log::warning('Post-registration audit failed', ['error' => $e->getMessage()]);
        }

        FundiRegistrationNotifier::notifyAdministrators($technician);

        return $this->successResponse([
            'user'                => $user->only(['id', 'name', 'email', 'phone', 'status']),
            'technician_id'       => $technician->id,
            'status'              => 'pending_verification',
            'phone_verified'      => true,
            'fcm_registered'      => !empty($fcmToken),
            'has_payment_account' => $hasPaymentAccount,
            'area'                => $technician->area,
            'latitude'            => $technician->latitude,
            'longitude'           => $technician->longitude,
            'services'            => $technician->services()->get(['services.id', 'services.name']),
        ], 'Registration submitted. Waiting for admin approval.');
    }

    // ═══════════════════════════════════════════════════════
    // STATUS — drafts (public)
    // ═══════════════════════════════════════════════════════
    public function registrationStatus($id)
    {
        $draft = RegistrationDraft::find($id);

        if (!$draft) {
            return $this->notFound('Registration not found.');
        }

        return $this->successResponse([
            'draft_id'               => $draft->id,
            'registration_step'      => (int) $draft->registration_step,
            'registration_completed' => false,
            'can_proceed'            => $draft->canProceed(),
            'otp_verified'           => $draft->isOtpVerified(),
            'fingerprint_enrolled'   => (bool) $draft->fingerprint_enrolled,
            'face_enrolled'          => (bool) $draft->face_enrolled,
            'area'                   => $draft->area,
            'latitude'               => $draft->latitude,
            'longitude'              => $draft->longitude,
            'service_ids'            => $draft->service_ids ?? [],
        ]);
    }

    // ═══════════════════════════════════════════════════════
    // STATUS — authenticated technician
    // ═══════════════════════════════════════════════════════
    public function myRegistrationStatus(Request $request)
    {
        $user = $request->user();

        if (!$user instanceof User) {
            return $this->unauthorized('A user session is required.');
        }

        $technician = $user->technician;

        if (!$technician) {
            return $this->notFound('Technician profile not found.');
        }

        return $this->successResponse([
            'user_id'                => $user->id,
            'technician_id'          => $technician->id,
            'registration_step'      => (int) $technician->registration_step,
            'registration_completed' => (bool) $technician->registration_completed,
            'verification_status'    => $technician->verification_status,
            'verified'               => (bool) $technician->verified,
            'phone_verified'         => !empty($user->phone_verified_at),
            'email_verified'         => !empty($user->email_verified_at),
            'account_status'         => $user->status,
            'is_active'              => (bool) $user->is_active,
            'approval_pending'       => $technician->registration_completed
                && $technician->verification_status === 'pending',
            'area'                   => $technician->area,
            'latitude'               => $technician->latitude,
            'longitude'              => $technician->longitude,
            'services'               => $technician->services()->get(['services.id', 'services.name']),
        ], 'Registration status retrieved.');
    }

    // ═══════════════════════════════════════════════════════
    // FCM DEVICE TOKEN
    // ═══════════════════════════════════════════════════════
    public function updateFcmToken(Request $request)
    {
        $request->validate(['fcm_device_token' => 'required|string|max:4096']);

        $user = $request->user();
        if (!$user instanceof User) {
            return $this->unauthorized('A user session is required.');
        }

        $user->update(['fcm_device_token' => $request->fcm_device_token]);

        $this->logAudit('update_fcm_token', 'user', $user->id, 'FCM token refreshed');

        return $this->successResponse(null, 'FCM device token saved.');
    }

    // ═══════════════════════════════════════════════════════
    // ADMIN: APPROVE / VERIFY
    // ═══════════════════════════════════════════════════════
    public function approve($id, ApprovalNotificationService $notifier, SmsNotificationService $sms)
    {
        return $this->approveTechnician(
            $id, $notifier, $sms,
            requireCompleted: true,
            event: 'approved',
            message: 'Technician approved successfully.'
        );
    }

    public function verify($id, ApprovalNotificationService $notifier, SmsNotificationService $sms)
    {
        return $this->approveTechnician(
            $id, $notifier, $sms,
            requireCompleted: false,
            event: 'verified',
            message: 'Technician verified successfully.'
        );
    }

    // ═══════════════════════════════════════════════════════
    // ADMIN: UNLOCK (account locked after failed logins)
    // ═══════════════════════════════════════════════════════

    /** POST /v20/admin/technicians/{id}/unlock  ({id} = technician id) */
    public function unlock($id, UnlockNotificationService $notifier): JsonResponse
    {
        $this->checkPermission('technicians.unlock');

        $technician = Technician::with('user')->find($id);

        return $this->performUnlock($technician, $notifier);
    }

    /** POST /v20/admin/users/{userId}/unlock-technician  ({userId} = user id) */
    public function unlockByUser($userId, UnlockNotificationService $notifier): JsonResponse
    {
        $this->checkPermission('technicians.unlock');

        $technician = Technician::with('user')->where('user_id', $userId)->first();

        return $this->performUnlock($technician, $notifier);
    }

    private function performUnlock(?Technician $technician, UnlockNotificationService $notifier): JsonResponse
    {
        if (!$technician || !$technician->user) {
            return $this->notFound('Technician not found.');
        }

        $user = $technician->user;

        if (!$user->isLockedByFailedLogins()) {
            return $this->errorResponse('This account is not locked.', 422);
        }

        try {
            DB::transaction(function () use ($user) {
                $user->forceFill(['locked_until' => null, 'locked_at' => null])->save();

                // Reset the live failed-login counter (used by AuthController::login),
                // so the next typo does not re-lock immediately.
                Cache::forget('login_fail:' . $user->id);

                // Also clear the stored attempt rows for every identifier.
                $logins = collect([$user->email])
                    ->merge($user->phone ? $this->phoneVariants((string) $user->phone) : [])
                    ->filter()
                    ->map(fn ($v) => mb_strtolower(trim((string) $v)))
                    ->unique()
                    ->values()
                    ->all();

                if (!empty($logins)) {
                    FailedLoginAttempt::whereIn(DB::raw('LOWER(login)'), $logins)->delete();
                }
            });
        } catch (\Throwable $e) {
            Log::error('Technician unlock failed', [
                'technician_id' => $technician->id,
                'error'         => $e->getMessage(),
            ]);
            return $this->serverError('Unlock failed. Please try again.');
        }

        // In-app notification and email, to the technician only. No SMS. Never blocks the unlock.
        try {
            $notifier->notifyUnlocked($user, $technician->id);
        } catch (\Throwable $e) {
            Log::warning('Unlock notifier failed', [
                'technician_id' => $technician->id,
                'error'         => $e->getMessage(),
            ]);
        }

        // Header pop-up (push) to the fundi's device. Never blocks the unlock.
        $this->sendUnlockPush($user, $technician->id);

        $this->logAudit(
            'unlock_technician',
            'technician',
            $technician->id,
            "Technician #{$technician->id} unlocked after failed-login lock"
        );

        return $this->successResponse($technician->fresh()->load('user'), 'Technician account unlocked.');
    }

    /** Visible header pop-up telling the fundi the account is unlocked (EN / SW). */
    private function sendUnlockPush(User $user, int $technicianId): void
    {
        try {
            $sw = $user->locale === 'sw';

            $title = $sw ? 'Akaunti yako imefunguliwa' : 'Your account is unlocked';
            $body  = $sw
                ? 'Akaunti yako imefunguliwa. Sasa unaweza kuingia kwenye programu.'
                : 'Your account has been unlocked. You can now log in to the app.';

            // PushGateway never throws and logs undelivered pushes itself.
            app(PushGateway::class)->toUser(
                $user,
                $title,
                $body,
                'fundi_account_unlocked',
                [
                    'technician_id' => $technicianId,
                    'event'         => 'fundi_account_unlocked',
                ]
            );
        } catch (\Throwable $e) {
            Log::warning('Unlock push failed', [
                'user_id' => $user->id,
                'error'   => $e->getMessage(),
            ]);
        }
    }

    // ═══════════════════════════════════════════════════════
    // PROFILE MANAGEMENT
    // ═══════════════════════════════════════════════════════
    public function getOwnProfile(Request $request)
    {
        $technician = $request->user()->technician()
            ->with('services', 'portfolios', 'user', 'paymentAccount')
            ->first();

        if (!$technician) {
            return $this->notFound('Technician profile not found.');
        }

        $technician->makeVisible(['nida', 'next_of_kin_name', 'next_of_kin_phone', 'next_of_kin_relationship']);

        return $this->successResponse($technician);
    }

    public function updateProfile(Request $request)
    {
        $technician = $request->user()->technician;

        if (!$technician) {
            return $this->notFound('Technician profile not found.');
        }

        $request->validate([
            'bio'         => 'nullable|string|max:2000',
            'hourly_rate' => 'nullable|numeric|min:0|max:999999.99',
            'area'        => 'nullable|string|max:255',
            'latitude'    => 'nullable|numeric|between:-90,90',
            'longitude'   => 'nullable|numeric|between:-180,180',
        ]);

        if ($this->changesLocation($request, $technician)) {
            return $this->errorResponse(
                'A location change needs admin approval. Update the app and use "Change location".',
                422
            );
        }

        $technician->update($request->only(['bio', 'hourly_rate']));

        $this->logAudit('update_technician_profile', 'technician', $technician->id, 'Profile updated');

        return $this->successResponse($technician->load('services'), 'Profile updated.');
    }

    private function changesLocation(Request $request, Technician $technician): bool
    {
        if ($request->filled('area')
            && mb_strtolower(trim((string) $request->input('area')))
                !== mb_strtolower(trim((string) $technician->area))) {
            return true;
        }

        foreach (['latitude', 'longitude'] as $field) {
            if ($request->filled($field)
                && ($technician->{$field} === null
                    || abs((float) $request->input($field) - (float) $technician->{$field}) > 0.00001)) {
                return true;
            }
        }

        return false;
    }

    public function uploadProfilePhoto(Request $request)
    {
        $request->validate([
            'profile_photo' => 'required|image|mimes:jpg,jpeg,png,webp|max:2048',
        ]);

        $technician = $request->user()->technician;

        if (!$technician) {
            return $this->notFound('Technician profile not found.');
        }

        if ($technician->profile_photo && Storage::disk('public')->exists($technician->profile_photo)) {
            Storage::disk('public')->delete($technician->profile_photo);
        }

        $path = $request->file('profile_photo')->store('technicians', 'public');
        $technician->update(['profile_photo' => $path]);

        $this->logAudit('upload_profile_photo', 'technician', $technician->id, 'Profile photo updated');

        return $this->successResponse([
            'profile_photo' => url('storage/' . $path),
        ], 'Profile photo updated successfully.');
    }

    // ═══════════════════════════════════════════════════════
    // LOCATION
    // ═══════════════════════════════════════════════════════
    public function updateLocation(Request $request)
    {
        $data = $request->validate([
            'latitude'  => 'required|numeric|between:-90,90',
            'longitude' => 'required|numeric|between:-180,180',
        ]);

        $technician = $request->user()->technician;

        if (!$technician) {
            return $this->notFound('Technician profile not found.');
        }

        $this->saveLiveLocation($technician, (float) $data['latitude'], (float) $data['longitude']);

        return $this->successResponse(null, 'Location updated.');
    }

    public function heartbeat(Request $request)
    {
        $data = $request->validate([
            'latitude'  => 'nullable|required_with:longitude|numeric|between:-90,90',
            'longitude' => 'nullable|required_with:latitude|numeric|between:-180,180',
        ]);

        $technician = $request->user()->technician;

        if (!$technician) {
            return $this->notFound('Technician profile not found.');
        }

        $this->recordHeartbeatKeepingLocation($technician);

        if (isset($data['latitude'], $data['longitude'])) {
            $this->saveLiveLocation($technician, (float) $data['latitude'], (float) $data['longitude']);
        }

        return $this->successResponse(null, 'Heartbeat recorded.');
    }

    private function recordHeartbeatKeepingLocation(Technician $technician): void
    {
        $approved = null;

        DB::transaction(function () use ($technician, &$approved) {
            $row = DB::table('technicians')->where('id', $technician->id);

            $approved = (clone $row)->lockForUpdate()->first(['latitude', 'longitude']);

            $technician->recordHeartbeat(null, null);

            (clone $row)->update([
                'latitude'  => $approved->latitude,
                'longitude' => $approved->longitude,
            ]);
        }, 3);

        // SPEED: this used to be $technician->refresh(), which re-read EVERY column
        // (including the big face / fingerprint images) on every heartbeat.
        // Only the approved location needs to be put back in memory.
        if ($approved) {
            $technician->forceFill([
                'latitude'  => $approved->latitude,
                'longitude' => $approved->longitude,
            ])->syncOriginalAttributes(['latitude', 'longitude']);
        }
    }

    private function saveLiveLocation(Technician $technician, float $lat, float $lng): void
    {
        $technician->forceFill([
            'live_latitude'            => $lat,
            'live_longitude'           => $lng,
            'live_location_updated_at' => now(),
            'location_updated_at'      => now(),
        ])->save();
    }

    // ═══════════════════════════════════════════════════════
    // PUBLIC ENDPOINTS
    // ═══════════════════════════════════════════════════════
    public function publicIndex(Request $request)
    {
        // SPEED: portfolios are loaded only when the app asks for them (_fields).
        // With no _fields this loads exactly what it loaded before.
        $with = ['user', 'services'];
        if ($this->wantsField('data.portfolios')) {
            $with[] = 'portfolios';
        }

        $query = Technician::with($with)
            ->where('verified', true)
            ->whereHas('user', fn ($q) => $q->where('is_active', true));

        if ($request->filled('service_id')) {
            $query->whereHas('services', fn ($q) => $q->where('services.id', $request->service_id));
        }

        if ($request->filled('search')) {
            $search = $request->search;
            $query->where(function ($q) use ($search) {
                $q->where('area', 'LIKE', "%{$search}%")
                  ->orWhereHas('user', fn ($uq) => $uq->where('name', 'LIKE', "%{$search}%"))
                  ->orWhereHas('services', function ($sq) use ($search) {
                      $sq->where('name', 'LIKE', "%{$search}%")
                         ->orWhere('swahili_name', 'LIKE', "%{$search}%");
                  });
            });
        }

        return $this->successResponse($query->paginate($request->input('per_page', 15)));
    }

    public function show($id)
    {
        $viewer       = auth('sanctum')->user();
        $isPrivileged = $viewer instanceof User && $viewer->can('technicians.view');

        $relations = ['user', 'services', 'portfolios'];
        if ($isPrivileged) {
            $relations[] = 'user.subscriptions.rateCard';
        }

        $technician = Technician::with($relations)->find($id);

        if (!$technician) {
            return $this->notFound('Technician not found.');
        }

        if ($isPrivileged) {
            $technician->makeVisible([
                'nida',
                'id_document_type',
                'id_document_image',
                'registration_step',
                'registration_completed',
                'verification_status',
                'verified',
                'last_activity_at',
                'location_updated_at',
            ]);
        }

        return $this->successResponse($technician);
    }

    // ═══════════════════════════════════════════════════════
    // TRACKING
    // ═══════════════════════════════════════════════════════
    public function getTrackingData(Request $request, $requestId)
    {
        $requestModel = ServiceRequest::with(['technician', 'customer'])->findOrFail($requestId);

        $technician = $requestModel->technician;
        $customer   = $requestModel->customer;

        if (!$technician || !$customer) {
            return $this->notFound('Technician or Customer not found.');
        }

        $hasLive = $technician->live_latitude !== null && $technician->live_longitude !== null;
        $techLat = $hasLive ? $technician->live_latitude : $technician->latitude;
        $techLng = $hasLive ? $technician->live_longitude : $technician->longitude;
        $custLat = $requestModel->latitude ?? $customer->latitude;
        $custLng = $requestModel->longitude ?? $customer->longitude;

        if (is_null($techLat) || is_null($techLng)) {
            return $this->successResponse([
                'technician_location' => null,
                'customer_location'   => ['lat' => $custLat, 'lng' => $custLng],
                'distance_km'         => null,
                'eta'                 => null,
            ], 'Technician location not available yet.');
        }

        $distance   = $this->haversineGreatCircleDistance($techLat, $techLng, $custLat, $custLng);
        $etaMinutes = $distance > 0 ? ($distance / 30) * 60 : 0;

        return $this->successResponse([
            'technician_location' => ['lat' => (float) $techLat, 'lng' => (float) $techLng],
            'customer_location'   => ['lat' => (float) $custLat, 'lng' => (float) $custLng],
            'distance_km'         => round($distance, 2),
            'eta'                 => now()->addMinutes($etaMinutes)->toIso8601String(),
        ], 'Tracking data retrieved.');
    }

    // ═══════════════════════════════════════════════════════
    // ADMIN — single list (legacy)
    // ═══════════════════════════════════════════════════════
    public function adminIndex(Request $request)
    {
        $this->checkPermission('technicians.view');

        $query = Technician::with(['user', 'services', 'portfolios']);

        $this->applyAdminSearch($query, $request->input('search'));

        return $this->successResponse($query->paginate((int) $request->input('per_page', 15)));
    }

    // ═══════════════════════════════════════════════════════
    // ADMIN — split lists (with pending change-request counts)
    // ═══════════════════════════════════════════════════════
    public function adminPendingIndex(Request $request)
    {
        $this->checkPermission('technicians.view');

        $query = Technician::with(['user', 'services', 'portfolios'])
            ->where(function ($q) {
                $q->where('verified', false)
                  ->orWhere('verification_status', '!=', 'approved')
                  ->orWhereNull('verification_status');
            });

        $this->withPendingChangeCounts($query);
        $this->applyAdminSearch($query, $request->input('search'));

        return $this->successResponse(
            $query->latest('created_at')->paginate((int) $request->input('per_page', 15))
        );
    }

    public function adminApprovedIndex(Request $request)
    {
        $this->checkPermission('technicians.view');

        $query = Technician::with(['user.subscriptions.rateCard', 'services', 'portfolios'])
            ->where('verified', true)
            ->where('verification_status', 'approved');

        $this->withPendingChangeCounts($query);
        $this->applyAdminSearch($query, $request->input('search'));

        return $this->successResponse(
            $query->latest('created_at')->paginate((int) $request->input('per_page', 15))
        );
    }

    // ═══════════════════════════════════════════════════════
    // ADMIN — biometrics
    // ═══════════════════════════════════════════════════════
    public function adminBiometrics($id)
    {
        $this->checkPermission('technicians.view');

        // The 'lean' scope skips the big face / fingerprint images on normal queries.
        // This screen is the one place that needs them, so the scope is switched off here.
        $technician = Technician::withoutGlobalScope('lean')->with(['user', 'services'])->find($id);

        if (!$technician) {
            return $this->notFound('Technician not found.');
        }

        $technician->makeVisible([
            'nida',
            'fingerprint_data',
            'face_data',
            'id_document_image',
        ]);

        $idDocUrl = $technician->id_document_image
            ? url('storage/' . ltrim($technician->id_document_image, '/'))
            : null;

        $profilePhotoUrl = $technician->profile_photo
            ? url('storage/' . ltrim($technician->profile_photo, '/'))
            : null;

        return $this->successResponse([
            'technician_id'         => $technician->id,
            'user'                  => $technician->user?->only(['id', 'name', 'email', 'phone']),
            'profile_photo_url'     => $profilePhotoUrl,

            'nida'                  => $technician->nida,
            'id_document_type'      => $technician->id_document_type,
            'id_document_image_url' => $idDocUrl,

            'fingerprint_enrolled'    => (bool) $technician->fingerprint_enrolled,
            'fingerprint_data'        => $technician->fingerprint_data,
            'fingerprint_captured_at' => $technician->fingerprint_captured_at,
            'fingerprint_hash'        => $technician->fingerprint_hash,
            'fingerprint_template'    => $technician->fingerprint_template,

            'face_enrolled'    => (bool) $technician->face_enrolled,
            'face_data'        => $technician->face_data,
            'face_captured_at' => $technician->face_captured_at,

            'fingerprint_hand' => $technician->fingerprint_hand,
            'thumb_image'      => $technician->fingerprint_image,
            'liveness_frames'  => json_decode((string) $technician->face_liveness, true) ?: [],

            'next_of_kin_name'         => $technician->next_of_kin_name,
            'next_of_kin_phone'        => $technician->next_of_kin_phone,
            'next_of_kin_relationship' => $technician->next_of_kin_relationship,

            'area'      => $technician->area,
            'latitude'  => $technician->latitude,
            'longitude' => $technician->longitude,

            'services'  => $technician->services->map(fn ($s) => [
                'id'   => $s->id,
                'name' => $s->name,
            ])->values(),

            'registration_step'      => (int) $technician->registration_step,
            'registration_completed' => (bool) $technician->registration_completed,
            'verification_status'    => $technician->verification_status,
            'verified'               => (bool) $technician->verified,
        ]);
    }

    // ═══════════════════════════════════════════════════════
    // PRIVATE — step 1 account validation
    // ═══════════════════════════════════════════════════════
    private function normalizeAccountInput(Request $request): void
    {
        $email = strtolower(trim((string) $request->input('email', '')));

        $request->merge([
            'phone' => $this->normalizePhone((string) $request->input('phone', '')),
            'email' => $email !== '' ? $email : null,
        ]);
    }

    private function accountRules(): array
    {
        return [
            'name'     => 'required|string|min:2|max:255',
            'email'    => 'nullable|email:rfc|max:255',
            'password' => 'required|string|min:8|confirmed',
            'phone'    => [
                'required', 'string',
                function ($attr, $value, $fail) {
                    if (!$this->isValidPhone($value)) {
                        $fail('Enter a valid phone number.');
                    }
                },
            ],
        ];
    }

    /** Null when both the phone and the email are free to use. */
    private function accountConflictMessage(string $phone, ?string $email): ?string
    {
        if ($conflict = $this->findUserByPhone($phone)) {
            return $this->phoneConflictMessage($conflict);
        }
        if ($email && ($conflict = $this->findUserByEmail($email))) {
            return $this->emailConflictMessage($conflict);
        }

        return null;
    }

    // ═══════════════════════════════════════════════════════
    // PRIVATE — user conflict helpers (soft-delete aware)
    // ═══════════════════════════════════════════════════════
    private function userQuery(): Builder
    {
        $usesSoftDeletes = in_array(
            SoftDeletes::class,
            class_uses_recursive(User::class),
            true
        );

        return $usesSoftDeletes ? User::withTrashed() : User::query();
    }

    private function findUserByPhone(string $phone): ?User
    {
        return $this->userQuery()
            ->whereIn('phone', $this->phoneVariants($phone))
            ->first();
    }

    private function findUserByEmail(string $email): ?User
    {
        return $this->userQuery()
            ->where('email', strtolower(trim($email)))
            ->first();
    }

    private function phoneConflictMessage(User $existing): string
    {
        $isTrashed = method_exists($existing, 'trashed') && $existing->trashed();

        return $isTrashed
            ? 'This phone number belongs to a previously deleted account. '
              . 'Please contact support to restore it, or use a different number.'
            : 'This phone number is already registered. '
              . 'Please log in, reset your password, or use a different number.';
    }

    private function emailConflictMessage(User $existing): string
    {
        $isTrashed = method_exists($existing, 'trashed') && $existing->trashed();

        return $isTrashed
            ? 'This email belongs to a previously deleted account. '
              . 'Please contact support to restore it, or use a different email.'
            : 'This email is already registered. '
              . 'Please log in, reset your password, or use a different email.';
    }

    // ═══════════════════════════════════════════════════════
    // PRIVATE — shared admin search
    // ═══════════════════════════════════════════════════════
    private function applyAdminSearch($query, ?string $search): void
    {
        if (!$search) {
            return;
        }

        $query->where(function ($q) use ($search) {
            $q->where('area', 'LIKE', "%{$search}%")
              ->orWhereHas('user', function ($uq) use ($search) {
                  $uq->where('name', 'LIKE', "%{$search}%")
                     ->orWhere('email', 'LIKE', "%{$search}%")
                     ->orWhere('phone', 'LIKE', "%{$search}%");
              })
              ->orWhereHas('services', function ($sq) use ($search) {
                  $sq->where('name', 'LIKE', "%{$search}%")
                     ->orWhere('swahili_name', 'LIKE', "%{$search}%");
              });
        });
    }

    private function withPendingChangeCounts($query): void
    {
        $query->withCount([
            'locationChangeRequests as pending_location_changes_count' => fn ($q) => $q->where('status', 'pending'),
            'serviceChangeRequests as pending_service_changes_count'   => fn ($q) => $q->where('status', 'pending'),
        ]);
    }

    // ═══════════════════════════════════════════════════════
    // PRIVATE — phone / email helpers
    // ═══════════════════════════════════════════════════════
    private function normalizePhone(string $raw): string
    {
        $digits = preg_replace('/\D+/', '', $raw) ?? '';

        if (str_starts_with($digits, '00')) {
            return substr($digits, 2);
        }
        if (str_starts_with($digits, '0')) {
            return '255' . substr($digits, 1);
        }

        return $digits;
    }

    private function isValidPhone(string $normalized): bool
    {
        if (!preg_match('/^\d{9,15}$/', $normalized)) {
            return false;
        }
        if (str_starts_with($normalized, '255')) {
            return (bool) preg_match('/^255[67]\d{8}$/', $normalized);
        }
        return true;
    }

    private function phoneVariants(string $phone): array
    {
        $raw = trim($phone);
        $n   = $this->normalizePhone($raw);

        $variants = [$n, '+' . $n, $raw];

        if (str_starts_with($n, '255')) {
            $variants[] = '0' . substr($n, 3);
        }

        return array_values(array_unique(array_filter(
            array_map('trim', $variants),
            fn ($v) => $v !== ''
        )));
    }

    private function resolveDraft(string $identifier, ?int $draftId): ?RegistrationDraft
    {
        $identifier = trim($identifier);
        $query      = RegistrationDraft::query();

        if ($draftId) {
            $query->whereKey($draftId);
        }

        if (filter_var($identifier, FILTER_VALIDATE_EMAIL)) {
            $query->where('email', strtolower($identifier));
        } else {
            $query->whereIn('phone', $this->phoneVariants($identifier));
        }

        return $query->latest('id')->first();
    }

    // ═══════════════════════════════════════════════════════
    // PRIVATE — draft helpers
    // ═══════════════════════════════════════════════════════
    private function draftOrFail(Request $request): RegistrationDraft
    {
        $subject = $request->user();

        abort_unless(
            $subject instanceof RegistrationDraft,
            403,
            'A registration session token is required.'
        );

        abort_if(
            !$subject->canProceed(),
            422,
            'Registration session expired or already submitted.'
        );

        abort_unless(
            $subject->isOtpVerified(),
            403,
            'Verify your phone/email with OTP before continuing registration.'
        );

        return $subject;
    }

    private function limitBiometric(string $key, int $max): void
    {
        abort_if(RateLimiter::tooManyAttempts($key, $max), 429, 'Too many attempts. Please wait and try again.');
        RateLimiter::hit($key, 600);
    }

    private function fileToBase64(UploadedFile $file): string
    {
        return base64_encode(file_get_contents($file->getRealPath()));
    }

    private function issueDraftToken(RegistrationDraft $draft, string $message): JsonResponse
    {
        $draft->tokens()->delete();
        $token = $draft->createToken('registration')->plainTextToken;

        return $this->successResponse([
            'draft_id'           => $draft->id,
            'registration_token' => $token,
            'step'               => $draft->registration_step,
        ], $message);
    }

    private function createVerificationOtpForDraft(
        RegistrationDraft $draft,
        string $plainOtp,
        Request $request
    ): Otp {
        Otp::where('type', Otp::TYPE_EMAIL_VERIFICATION)
            ->where('phone', $draft->phone)
            ->delete();

        $otp = Otp::create([
            'email'      => $draft->email,
            'phone'      => $draft->phone,
            'otp'        => Hash::make($plainOtp),
            'token'      => Otp::generateToken(),
            'type'       => Otp::TYPE_EMAIL_VERIFICATION,
            'name'       => $draft->name,
            'expires_at' => now()->addMinutes(10),
            'is_used'    => false,
            'attempts'   => 0,
            'ip_address' => $request->ip(),
            'user_agent' => $request->userAgent(),
        ]);

        $otp->plain_otp = $plainOtp;

        return $otp;
    }

    private function deliverVerificationOtpForDraft(
        RegistrationDraft $draft,
        Otp $otp,
        string $plainOtp,
        OtpDeliveryService $otpDelivery
    ): array {
        $transient = new User([
            'name'  => $draft->name,
            'email' => $draft->email,
            'phone' => $draft->phone,
        ]);
        $transient->id = null;

        $result = $this->deliverVerificationOtp($transient, $otp, $plainOtp, $otpDelivery);

        return $this->emailDraftOtp($draft, $plainOtp, $result);
    }

    /**
     * Always emails the code when the fundi gave an email. It does not trust
     * the delivery service's "email_sent" flag. Never throws: a mail problem must not block sign-up.
     */
    private function emailDraftOtp(RegistrationDraft $draft, string $plainOtp, array $result): array
    {
        if (empty($draft->email)) {
            Log::info('Fundi OTP email skipped: no email on draft', ['draft_id' => $draft->id]);
            return $result;
        }

        try {
            // url is null: a draft has no User row yet, so a verify link would fail.
            Mail::to($draft->email)->send(new OtpMail(
                $plainOtp,
                $draft->email,
                $draft->name,
                'email_verification',
                null,
                10
            ));
        } catch (\Throwable $e) {
            Log::warning('Fundi OTP email failed', [
                'draft_id' => $draft->id,
                'error'    => $e->getMessage(),
            ]);

            return $result;
        }

        Log::info('Fundi OTP email sent', ['draft_id' => $draft->id, 'mailer' => config('mail.default')]);

        $result['email_sent']      = true;
        $result['failed_channels'] = array_values(array_diff($result['failed_channels'], ['email']));

        if (!$result['success']) {
            $result['success']         = true;
            $result['status']          = 'sent';
            $result['primary_channel'] = 'email';
            $result['primary_sent_to'] = $draft->email;
            $result['message']         = "A verification code has been sent to your email ({$draft->email}).";
        } elseif ($result['sms_sent']) {
            $result['message'] = 'A verification code has been sent to your phone and email.';
        }

        return $result;
    }

    // ═══════════════════════════════════════════════════════
    // PRIVATE — OTP delivery
    // ═══════════════════════════════════════════════════════
    private function deliverVerificationOtp(
        User $user,
        Otp $otp,
        string $plainOtp,
        OtpDeliveryService $otpDelivery
    ): array {
        try {
            $result = $otpDelivery->deliver(
                $user,
                $otp,
                method_exists($otp, 'getVerificationUrl') ? $otp->getVerificationUrl() : null
            );
        } catch (\Throwable $e) {
            Log::error('OTP delivery threw unexpectedly', [
                'user_id' => $user->id,
                'phone'   => $user->phone,
                'email'   => $user->email,
                'error'   => $e->getMessage(),
            ]);

            return [
                'success'         => false,
                'status'          => 'none',
                'sms_sent'        => false,
                'email_sent'      => false,
                'failed_channels' => [],
                'primary_channel' => 'none',
                'primary_sent_to' => null,
                'message'         => 'We could not deliver the verification code. Please use the resend option.',
            ];
        }

        $channel = $result['channel'] ?? 'failed';
        $success = (bool) ($result['success'] ?? !in_array($channel, ['failed', 'none'], true));
        $smsSent = (bool) ($result['sms_sent'] ?? ($channel === 'sms'));

        return [
            'success'         => $success,
            'status'          => $result['status'] ?? 'none',
            'sms_sent'        => $smsSent,
            'email_sent'      => (bool) ($result['email_sent'] ?? ($channel === 'email')),
            'failed_channels' => $result['failed_channels'] ?? [],
            'primary_channel' => $success ? $channel : 'none',
            'primary_sent_to' => $success ? ($result['otp_sent_to'] ?? null) : null,
            'message'         => $result['message'] ?? 'Verification code generated.',
        ];
    }

    private function buildOtpMessage(User $user, bool $sms, bool $email): string
    {
        if ($sms && $email) {
            return 'A verification code has been sent to your phone and email.';
        }
        if ($sms) {
            return "A verification code has been sent via SMS to {$user->phone}.";
        }
        if ($email) {
            return "A verification code has been sent to your email ({$user->email}).";
        }

        return 'We could not deliver the verification code. Please use the resend option.';
    }

    // ═══════════════════════════════════════════════════════
    // PRIVATE — approval
    // ═══════════════════════════════════════════════════════
    private function approveTechnician(
        $id,
        ApprovalNotificationService $notifier,
        SmsNotificationService $sms,
        bool $requireCompleted,
        string $event,
        string $message
    ): JsonResponse {
        $technician = Technician::with('user')->find($id);

        if (!$technician) {
            return $this->notFound('Technician not found.');
        }
        if ($requireCompleted && !$technician->registration_completed) {
            return $this->errorResponse('Technician has not completed registration.', 422);
        }
        if ($technician->verified && $technician->verification_status === 'approved') {
            return $this->errorResponse('Technician is already approved.', 422);
        }
        if (!$technician->user) {
            return $this->errorResponse('Technician has no user account.', 422);
        }

        try {
            $this->activateApprovedTechnician($technician);
        } catch (\Throwable $e) {
            Log::error('Technician approval failed', [
                'technician_id' => $id,
                'error'         => $e->getMessage(),
            ]);
            return $this->serverError('Approval failed: ' . $e->getMessage());
        }

        try {
            $notifier->notifyApproved($technician->user, null, $technician->id, $event);
        } catch (\Throwable $e) {
            Log::warning('Approval notifier failed', [
                'technician_id' => $technician->id,
                'error'         => $e->getMessage(),
                'at'            => $e->getFile() . ':' . $e->getLine(),
            ]);
        }

        $this->logAudit(
            "{$event}_technician",
            'technician',
            $technician->id,
            "Technician #{$technician->id} {$event}"
        );

        return $this->successResponse($technician->fresh()->load('user'), $message);
    }

    private function activateApprovedTechnician(Technician $technician): void
    {
        DB::beginTransaction();
        try {
            $technician->update([
                'verified'            => true,
                'verification_status' => 'approved',
            ]);

            $technician->user->update([
                'status'    => 'active',
                'is_active' => true,
            ]);

            DB::commit();
        } catch (\Throwable $e) {
            DB::rollBack();
            throw $e;
        }
    }

    private function haversineGreatCircleDistance(
        $latitudeFrom, $longitudeFrom,
        $latitudeTo,   $longitudeTo,
        $earthRadius = 6371
    ) {
        $latFrom = deg2rad($latitudeFrom);
        $lonFrom = deg2rad($longitudeFrom);
        $latTo   = deg2rad($latitudeTo);
        $lonTo   = deg2rad($longitudeTo);

        $latDelta = $latTo - $latFrom;
        $lonDelta = $lonTo - $lonFrom;

        $angle = 2 * asin(sqrt(
            pow(sin($latDelta / 2), 2) +
            cos($latFrom) * cos($latTo) * pow(sin($lonDelta / 2), 2)
        ));

        return $angle * $earthRadius;
    }

    // ═══════════════════════════════════════════════════════
    // PRIVATE — geocoding helper
    // ═══════════════════════════════════════════════════════
    private function validateAndGeocodeArea(
        string $area,
        ?float $lat,
        ?float $lng,
        GeocodingService $geocoder
    ): array {
        if ($lat !== null && $lng !== null) {
            return ['lat' => $lat, 'lng' => $lng];
        }

        $coords = $geocoder->geocode($area);
        if (!$coords)  {
            abort(422, "Could not locate the area '{$area}'. Please check the spelling or provide latitude/longitude.");
        }

        return $coords;
    }

    private function fingerprintTakenResponse(): JsonResponse
    {
        return response()->json([
            'success' => false,
            'message' => 'A technician account is already registered on this device. Please sign in or contact OG Plus support for assistance.',
            'data'    => ['code' => 'fingerprint_already_registered'],
        ], 409);
    }
}
