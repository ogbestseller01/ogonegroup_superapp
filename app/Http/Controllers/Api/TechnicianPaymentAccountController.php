<?php

namespace App\Http\Controllers\Api;

use App\Models\RegistrationDraft;
use App\Models\Technician;
use App\Models\TechnicianPaymentAccount;
use App\Models\User;
use App\Traits\Auditable;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Log;
use Illuminate\Validation\Rule;

/**
 * FUNDI payout account (bank account number, Lipa number or mobile number).
 *
 *  Registration (Bearer = registration token), OPTIONAL last step:
 *    GET / POST / DELETE  /v19/technicians/register/payment-account
 *
 *  Logged-in fundi (Bearer = session token):
 *    GET / PUT / DELETE   /v19/technicians/payment-account
 *
 * The account number is never written to logs or the audit trail.
 */
class TechnicianPaymentAccountController extends BaseApiController
{
    use Auditable;

    // ═══════════════════════════════════════════════════════
    // REGISTRATION (draft)
    // ═══════════════════════════════════════════════════════

    public function showDraft(Request $request): JsonResponse
    {
        $draft = $this->draftOrFail($request);

        $account = TechnicianPaymentAccount::where('registration_draft_id', $draft->id)->first();

        return $this->successResponse(
            ['payment_account' => $account],
            'Payment account retrieved.'
        );
    }

    /** Does not change registration_step: this step is optional. */
    public function storeDraft(Request $request): JsonResponse
    {
        $draft = $this->draftOrFail($request);

        abort_if(
            $draft->registration_step < 5,
            422,
            'Complete the emergency contact step first.'
        );

        $data = $this->validateAccount($request);

        try {
            $account = TechnicianPaymentAccount::updateOrCreate(
                ['registration_draft_id' => $draft->id],
                $data
            );
        } catch (\Throwable $e) {
            Log::error('storeDraft payment account failed', [
                'draft_id' => $draft->id,
                'error'    => $e->getMessage(),
                'at'       => $e->getFile() . ':' . $e->getLine(),
            ]);

            return $this->serverError(
                config('app.debug')
                    ? 'Could not save payment account: ' . $e->getMessage()
                    : 'Could not save payment account. Please try again.'
            );
        }

        return $this->successResponse(
            ['payment_account' => $account],
            'Payment account saved.'
        );
    }

    public function destroyDraft(Request $request): JsonResponse
    {
        $draft = $this->draftOrFail($request);

        TechnicianPaymentAccount::where('registration_draft_id', $draft->id)->delete();

        return $this->successResponse(
            ['payment_account' => null],
            'Payment account removed.'
        );
    }

    // ═══════════════════════════════════════════════════════
    // LOGGED-IN FUNDI
    // ═══════════════════════════════════════════════════════

    public function show(Request $request): JsonResponse
    {
        $technician = $this->technicianOrFail($request);

        $account = TechnicianPaymentAccount::where('technician_id', $technician->id)->first();

        return $this->successResponse(
            ['payment_account' => $account],
            'Payment account retrieved.'
        );
    }

    /** Create or replace. Needs the password because this is where money goes. */
    public function update(Request $request): JsonResponse
    {
        $technician = $this->technicianOrFail($request);

        $data = $this->validateAccount($request);

        if (!$this->passwordConfirmed($request)) {
            return $this->errorResponse('Password is incorrect.', 422);
        }

        try {
            $account = TechnicianPaymentAccount::updateOrCreate(
                ['technician_id' => $technician->id],
                $data
            );
        } catch (\Throwable $e) {
            Log::error('update payment account failed', [
                'technician_id' => $technician->id,
                'error'         => $e->getMessage(),
                'at'            => $e->getFile() . ':' . $e->getLine(),
            ]);

            return $this->serverError(
                config('app.debug')
                    ? 'Could not save payment account: ' . $e->getMessage()
                    : 'Could not save payment account. Please try again.'
            );
        }

        $this->logAudit(
            'update_payment_account',
            'technician',
            $technician->id,
            "Payment account saved (type={$account->account_type})"
        );

        return $this->successResponse(
            ['payment_account' => $account],
            'Payment account saved.'
        );
    }

    public function destroy(Request $request): JsonResponse
    {
        $technician = $this->technicianOrFail($request);

        if (!$this->passwordConfirmed($request)) {
            return $this->errorResponse('Password is incorrect.', 422);
        }

        $deleted = TechnicianPaymentAccount::where('technician_id', $technician->id)->delete();

        if ($deleted) {
            $this->logAudit(
                'delete_payment_account',
                'technician',
                $technician->id,
                'Payment account removed'
            );
        }

        return $this->successResponse(
            ['payment_account' => null],
            'Payment account removed.'
        );
    }

    // ═══════════════════════════════════════════════════════
    // PRIVATE
    // ═══════════════════════════════════════════════════════

    private function validateAccount(Request $request): array
    {
        $type = (string) $request->input('account_type', '');

        $request->merge([
            'account_number' => $this->cleanNumber($type, (string) $request->input('account_number', '')),
            'account_name'   => trim((string) $request->input('account_name', '')),
            'provider_name'  => trim((string) $request->input('provider_name', '')) ?: null,
        ]);

        [$pattern, $message] = match ($type) {
            TechnicianPaymentAccount::TYPE_LIPA =>
                ['/^\d{4,12}$/', 'Enter a valid Lipa number (4 to 12 digits).'],
            TechnicianPaymentAccount::TYPE_MOBILE =>
                ['/^255[67]\d{8}$/', 'Enter a valid mobile number, e.g. 0712345678.'],
            default =>
                ['/^\d{6,20}$/', 'Enter a valid bank account number (6 to 20 digits).'],
        };

        return $request->validate([
            'account_type'   => ['required', Rule::in(TechnicianPaymentAccount::TYPES)],
            'account_number' => ['required', 'string', 'regex:' . $pattern],
            'account_name'   => ['required', 'string', 'min:2', 'max:150'],
            'provider_name'  => ['nullable', 'string', 'max:100'],
        ], [
            'account_number.regex' => $message,
        ]);
    }

    /** Removes spaces, dashes and "+"; mobile numbers become 2557XXXXXXXX. */
    private function cleanNumber(string $type, string $raw): string
    {
        $value = preg_replace('/[\s\-+]+/', '', $raw) ?? '';

        if ($type === TechnicianPaymentAccount::TYPE_MOBILE) {
            if (str_starts_with($value, '2550')) {
                return '255' . substr($value, 4);
            }
            if (str_starts_with($value, '0')) {
                return '255' . substr($value, 1);
            }
            if (preg_match('/^[67]\d{8}$/', $value)) {
                return '255' . $value;
            }
        }

        return $value;
    }

    private function passwordConfirmed(Request $request): bool
    {
        $request->validate(['current_password' => 'required|string']);

        return Hash::check(
            (string) $request->input('current_password'),
            (string) $request->user()->password
        );
    }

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

    /** FUNDI only: customers, drafts and remember tokens are refused. */
    private function technicianOrFail(Request $request): Technician
    {
        $user = $request->user();

        abort_unless($user instanceof User, 403, 'A user session is required.');

        abort_if(
            $user->currentAccessToken()?->name === 'remember_token',
            401,
            'Saved login token cannot be used here. Please complete sign-in first.'
        );

        abort_unless($user->hasRole('FUNDI'), 403, 'Only technicians have a payment account.');

        $technician = $user->technician;

        abort_if(!$technician, 404, 'Technician profile not found.');

        return $technician;
    }
}