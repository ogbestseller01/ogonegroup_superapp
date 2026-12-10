<?php

namespace App\Support;

use App\Mail\NotificationMail;
use App\Models\User;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;
use Throwable;

/**
 * Sends a branded email to a user in their language (en / sw).
 * Texts come from lang/{en,sw}/mail.php under the given $key.
 * Never throws. Returns true only when the mail was handed to the mailer.
 * Users without an email address are skipped quietly.
 */
final class UserMailer
{
    /**
     * @param array<string,mixed> $replace placeholders, e.g. ['job' => 'J-1']
     * @param array<string,mixed> $rows    label key (lang mail.rows.*) => value
     * @param array{code?:string,tone?:string,url?:string} $extra
     */
    public static function send(?User $user, string $key, array $replace = [], array $rows = [], array $extra = []): bool
    {
        if (!$user || empty($user->email)) {
            return false;
        }

        try {
            $locale = $user->locale === 'sw' ? 'sw' : 'en';
            $swap   = $replace + ['name' => (string) $user->name];

            $title   = self::line("mail.{$key}.title", $swap, $locale);
            $subject = self::line("mail.{$key}.subject", $swap, $locale) ?: $title;

            $labelled = [];
            foreach ($rows as $rowKey => $value) {
                if ($value === null || $value === '') {
                    continue;
                }
                $labelled[self::line("mail.rows.{$rowKey}", [], $locale) ?: $rowKey] = (string) $value;
            }

            $content = [
                'locale'     => $locale,
                'section'    => self::line('mail.section', [], $locale),
                'tone'       => $extra['tone'] ?? 'info',
                'title'      => $title,
                'greeting'   => self::line('mail.greeting', ['name' => (string) $user->name], $locale),
                'intro'      => self::line("mail.{$key}.intro", $swap, $locale),
                'rows'       => $labelled,
                'code'       => $extra['code'] ?? null,
                'codeLabel'  => self::line("mail.{$key}.code_label", $swap, $locale),
                'note'       => self::line("mail.{$key}.note", $swap, $locale),
                'buttonText' => null,
                'buttonUrl'  => $extra['url'] ?? null,
                'footer'     => self::line('mail.footer', [], $locale),
            ];

            Mail::to($user->email)->send(new NotificationMail($subject, $content));

            return true;
        } catch (Throwable $e) {
            Log::warning('User email failed', [
                'user_id' => $user->id ?? null,
                'key'     => $key,
                'error'   => $e->getMessage(),
            ]);

            return false;
        }
    }

    /** Translated text; falls back to English; '' when the key does not exist. */
    private static function line(string $key, array $replace, string $locale): string
    {
        $text = trans($key, $replace, $locale);

        if ($text === $key) {
            $text = trans($key, $replace, 'en');
        }

        return $text === $key || !is_string($text) ? '' : $text;
    }
}