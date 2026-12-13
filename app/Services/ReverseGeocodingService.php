<?php

namespace App\Services;

use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Throwable;

/**
 * Coordinates → readable place name (OpenStreetMap Nominatim).
 * Results are cached. The public server allows about 1 request per second,
 * so lookups are serialised with a cache lock.
 */
class ReverseGeocodingService
{
    public function name(float $lat, float $lng, string $lang = 'en'): ?string
    {
        $key = sprintf('revgeo:%s:%.4f:%.4f', $lang, $lat, $lng);

        try {
            $cached = Cache::get($key);
            if ($cached !== null) {
                return $cached !== '' ? $cached : null;
            }

            return Cache::lock('revgeo:lock', 10)->block(3, function () use ($key, $lat, $lng, $lang) {
                $cached = Cache::get($key);
                if ($cached !== null) {
                    return $cached !== '' ? $cached : null;
                }

                $name = $this->lookup($lat, $lng, $lang);

                // Failures are remembered for 5 minutes only.
                Cache::put($key, $name ?? '', $name ? now()->addDays(30) : now()->addMinutes(5));
                usleep(1_000_000);

                return $name;
            });
        } catch (Throwable $e) {
            Log::warning('Reverse geocoding failed', ['error' => $e->getMessage()]);
            return null;
        }
    }

    private function lookup(float $lat, float $lng, string $lang): ?string
    {
        try {
            $res = Http::withHeaders(['User-Agent' => 'NearbyFundi/1.0 (com.ogonegroup.nearbyfundi)'])
                ->timeout(5)
                ->get('https://nominatim.openstreetmap.org/reverse', [
                    'format'          => 'jsonv2',
                    'lat'             => $lat,
                    'lon'             => $lng,
                    'zoom'            => 18,
                    'addressdetails'  => 1,
                    'accept-language' => $lang,
                ]);

            if (!$res->successful()) {
                return null;
            }

            $a = $res->json('address') ?? [];

            $parts = array_filter([
                $a['road'] ?? null,
                $a['neighbourhood'] ?? $a['suburb'] ?? $a['quarter'] ?? $a['village'] ?? null,
                $a['city'] ?? $a['town'] ?? $a['municipality'] ?? $a['county'] ?? null,
            ]);

            if ($parts) {
                return implode(', ', array_unique($parts));
            }

            $display = (string) $res->json('display_name', '');

            return $display !== ''
                ? implode(', ', array_slice(array_map('trim', explode(',', $display)), 0, 3))
                : null;
        } catch (Throwable $e) {
            Log::warning('Nominatim request failed', ['error' => $e->getMessage()]);
            return null;
        }
    }
}
