<?php

namespace App\Http\Controllers\Api;

use App\Models\AppDownloadQr;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;
use SimpleSoftwareIO\QrCode\Facades\QrCode;

class AppDownloadQrController extends BaseApiController
{
    private const IOS_RULE     = 'regex:#^https://apps\.apple\.com/#';
    private const ANDROID_RULE = 'regex:#^https://play\.google\.com/store/apps/#';

    // ───────────── ADMIN ─────────────

    public function index(Request $request)
    {
        $q = AppDownloadQr::latest('id');

        if ($s = trim((string) $request->query('search', ''))) {
            $q->where(fn ($w) => $w->where('label', 'like', "%{$s}%")
                ->orWhere('token', 'like', "%{$s}%"));
        }

        match ($request->query('status')) {
            'active'  => $q->valid(),
            'expired' => $q->expired(),
            'revoked' => $q->revoked(),
            default   => null,
        };

        $perPage = max(1, min((int) $request->query('per_page', 10), 100));

        return $this->successResponse(
            $q->paginate($perPage)->through(fn (AppDownloadQr $r) => $this->format($r))
        );
    }

    public function stats()
    {
        return $this->successResponse([
            'total'   => AppDownloadQr::count(),
            'active'  => AppDownloadQr::valid()->count(),
            'expired' => AppDownloadQr::expired()->count(),
            'revoked' => AppDownloadQr::revoked()->count(),
        ]);
    }

    public function show(int $id)
    {
        return $this->successResponse($this->format(AppDownloadQr::findOrFail($id)));
    }

    public function store(Request $request)
    {
        $data = $request->validate([
            'label'       => 'required|string|max:120',
            'ios_url'     => ['nullable', 'required_without:android_url', 'string', 'max:500', self::IOS_RULE],
            'android_url' => ['nullable', 'required_without:ios_url', 'string', 'max:500', self::ANDROID_RULE],
            'validity'    => ['required', Rule::in(AppDownloadQr::VALIDITIES)],
        ]);

        $qr = AppDownloadQr::create($data + [
            'token'      => AppDownloadQr::newToken(),
            'expires_at' => AppDownloadQr::expiryFor($data['validity']),
            'is_active'  => true,
            'created_by' => $request->user()?->id,
        ]);

        return $this->created($this->format($qr->refresh()), 'QR code created.');
    }

    /** Links can change any time: the printed QR stays the same. */
    public function update(Request $request, int $id)
    {
        $qr = AppDownloadQr::findOrFail($id);

        $data = $request->validate([
            'label'       => 'sometimes|required|string|max:120',
            'ios_url'     => ['sometimes', 'nullable', 'string', 'max:500', self::IOS_RULE],
            'android_url' => ['sometimes', 'nullable', 'string', 'max:500', self::ANDROID_RULE],
            'is_active'   => 'sometimes|boolean',
            'validity'    => ['sometimes', Rule::in(AppDownloadQr::VALIDITIES)],
        ]);

        $qr->fill($data);

        if (!$qr->ios_url && !$qr->android_url) {
            return response()->json(['success' => false, 'message' => 'Keep at least one store link.'], 422);
        }

        // Sending validity restarts the expiry from today
        if (isset($data['validity'])) {
            $qr->expires_at = AppDownloadQr::expiryFor($data['validity']);
        }

        $qr->save();

        return $this->successResponse($this->format($qr), 'QR code updated.');
    }

    public function destroy(int $id)
    {
        AppDownloadQr::findOrFail($id)->delete();

        return $this->successResponse(null, 'QR code deleted.');
    }

    // ───────────── PUBLIC ─────────────

    /** Page that opens after scanning. */
    public function landing(Request $request, string $token)
    {
        $qr = $this->usable($token);

        $chosen = $request->query('lang');
        $lang   = in_array($chosen, ['en', 'sw'], true)
            ? $chosen
            : (str_starts_with((string) $request->getPreferredLanguage(['en', 'sw']), 'sw') ? 'sw' : 'en');

        // Switching language is not a new scan
        if ($qr && !$chosen) {
            $qr->increment('scans_count', 1, ['last_scanned_at' => now()]);
        }

        $agent  = (string) $request->userAgent();
        $device = preg_match('/iPhone|iPad|iPod/i', $agent) ? 'ios'
            : (stripos($agent, 'Android') !== false ? 'android' : null);

        return response()
            ->view('app-download', compact('qr', 'device', 'lang'), $qr ? 200 : 410)
            ->header('Cache-Control', 'no-store');
    }

    /** Counts the click, then opens the store. */
    public function go(string $token, string $platform)
    {
        $qr  = $this->usable($token);
        $url = $qr?->{"{$platform}_url"};

        if (!$url) {
            return redirect()->to(rtrim(config('app.url'), '/') . "/api/v28/d/{$token}");
        }

        $qr->increment("{$platform}_clicks");

        return redirect()->away($url);
    }

    /** QR image (SVG) with the logo in the center. */
    public function image(Request $request, string $token)
    {
        $qr = AppDownloadQr::where('token', $token)->first();

        if (!$qr) {
            return $this->notFound('QR code not found.');
        }

        $size = max(128, min((int) $request->query('size', 512), 1024));
        $svg  = (string) QrCode::format('svg')->size($size)->margin(2)
            ->errorCorrection('H')->generate($qr->qr_payload);

        $logoPath = public_path('all_images/logo.png');

        if (file_exists($logoPath)) {
            $logo = base64_encode(file_get_contents($logoPath));
            $box  = $size * 0.22;
            $pos  = ($size - $box) / 2;
            $pad  = $size * 0.02;

            $overlay = '<rect x="' . ($pos - $pad) . '" y="' . ($pos - $pad) . '" width="' . ($box + 2 * $pad)
                . '" height="' . ($box + 2 * $pad) . '" rx="' . ($size * 0.03) . '" fill="#FFFFFF"/>'
                . '<image x="' . $pos . '" y="' . $pos . '" width="' . $box . '" height="' . $box
                . '" href="data:image/png;base64,' . $logo . '"/>';

            $svg = str_replace('</svg>', $overlay . '</svg>', $svg);
        }

        return response($svg, 200, [
            'Content-Type'  => 'image/svg+xml',
            'Cache-Control' => 'public, max-age=3600',
        ]);
    }

    // ───────────── HELPERS ─────────────

    private function usable(string $token): ?AppDownloadQr
    {
        return AppDownloadQr::valid()->where('token', $token)->first();
    }

    private function format(AppDownloadQr $r): array
    {
        return [
            'id'              => $r->id,
            'label'           => $r->label,
            'token'           => $r->token,
            'ios_url'         => $r->ios_url,
            'android_url'     => $r->android_url,
            'validity'        => $r->validity,
            'expires_at'      => $r->expires_at?->toIso8601String(),
            'status'          => $r->status,
            'is_active'       => $r->is_active,
            'scans_count'     => $r->scans_count,
            'ios_clicks'      => $r->ios_clicks,
            'android_clicks'  => $r->android_clicks,
            'last_scanned_at' => $r->last_scanned_at?->toIso8601String(),
            'qr_payload'      => $r->qr_payload,
            'qr_image_url'    => url("/api/v28/d/{$r->token}/image"),
        ];
    }
}