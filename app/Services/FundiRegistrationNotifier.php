<?php

namespace App\Services;

use App\Mail\NewFundiRegisteredMail;
use App\Models\Technician;
use App\Models\User;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;

/**
 * Emails ONLY the first active ADMINISTRATOR when a new fundi registers.
 * Includes duplicate protection using registration_email_sent_at.
 */
class FundiRegistrationNotifier
{
    public static function notifyAdministrators(Technician $technician): void
    {
        try {
            // DUPLICATE PROTECTION: If email was already sent, stop immediately.
            if ($technician->registration_email_sent_at) {
                Log::info('Registration email already sent for technician', [
                    'technician_id' => $technician->id,
                    'sent_at'       => $technician->registration_email_sent_at,
                ]);
                return; 
            }

            $technician->loadMissing(['user', 'services']);

            // Pick the first active admin
            $admin = User::role('ADMINISTRATOR')
                ->where('is_active', true)
                ->whereNotNull('email')
                ->where('email', '!=', '')
                ->first();

            if (!$admin) {
                Log::info('No active ADMINISTRATOR with an email to notify', [
                    'technician_id' => $technician->id,
                ]);
                return;
            }

            try {
                // Send the email
                Mail::to($admin->email)->send(new NewFundiRegisteredMail($technician));
                
                // Mark as sent immediately after successful send
                $technician->update(['registration_email_sent_at' => now()]);
                
            } catch (\Throwable $e) {
                Log::warning('New fundi email failed', [
                    'admin_id' => $admin->id,
                    'error'    => $e->getMessage(),
                ]);
            }
        } catch (\Throwable $e) {
            Log::warning('notifyAdministrators failed', ['error' => $e->getMessage()]);
        }
    }
}