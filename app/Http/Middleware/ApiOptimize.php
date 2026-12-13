<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/**
 * Makes every API JSON response smaller on the wire. Does not change any data.
 *
 *  1. gzip     - JSON usually shrinks 70-90%. Skipped when the client does not
 *                accept gzip, when the body is tiny, or when the web server
 *                already compressed it.
 *  2. ETag     - for GET requests only. If the app sends If-None-Match, an
 *                unchanged answer returns "304 Not Modified" with no body.
 *                An app that does not send If-None-Match never gets a 304.
 */
class ApiOptimize
{
    /** Bodies smaller than this are not worth compressing. */
    private const GZIP_MIN_BYTES = 1024;

    public function handle(Request $request, Closure $next): Response
    {
        /** @var Response $response */
        $response = $next($request);

        if (!$response instanceof JsonResponse) {
            return $response;
        }

        $content = (string) $response->getContent();

        $this->addVary($response, ['Accept-Encoding', 'Authorization']);

        // ── ETag / 304 (GET + HEAD, successful answers only) ──
        if ($request->isMethodCacheable() && $response->getStatusCode() === 200 && $content !== '') {
            $etag = 'W/"' . md5($content) . '"';

            $response->headers->set('ETag', $etag);
            $response->headers->set('Cache-Control', 'private, no-cache');

            $sent = array_map('trim', explode(',', (string) $request->headers->get('If-None-Match', '')));

            if (in_array($etag, $sent, true)) {
                $response->setNotModified();

                return $response;
            }
        }

        // ── gzip ──
        if (
            strlen($content) >= self::GZIP_MIN_BYTES
            && !$response->headers->has('Content-Encoding')
            && str_contains(strtolower((string) $request->headers->get('Accept-Encoding', '')), 'gzip')
            && function_exists('gzencode')
        ) {
            $gz = gzencode($content, 5);

            if ($gz !== false) {
                $response->setContent($gz);
                $response->headers->set('Content-Encoding', 'gzip');
                $response->headers->set('Content-Length', (string) strlen($gz));
            }
        }

        return $response;
    }

    private function addVary(Response $response, array $names): void
    {
        $current = array_filter(array_map('trim', explode(',', (string) $response->headers->get('Vary', ''))));

        foreach ($names as $name) {
            if (!in_array(strtolower($name), array_map('strtolower', $current), true)) {
                $current[] = $name;
            }
        }

        $response->headers->set('Vary', implode(', ', $current));
    }
}