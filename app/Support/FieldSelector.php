<?php

namespace App\Support;

/**
 * GraphQL-like field selection for JSON responses.
 *
 * The app asks only for what it needs:
 *
 *   ?_fields=user(id,name,phone),roles,token
 *
 * - Only SELECTS from data the endpoint already returns. It never adds data,
 *   so it cannot expose anything new.
 * - Any wrong syntax is ignored and the full normal response is returned,
 *   so an old app or a typo can never break a request.
 */
final class FieldSelector
{
    private const MAX_LENGTH = 600;
    private const MAX_DEPTH  = 5;

    /**
     * "a,b(c,d)" => ['a' => null, 'b' => ['c' => null, 'd' => null]]
     * Returns null when there is no (valid) selection.
     */
    public static function parse(?string $raw): ?array
    {
        $raw = preg_replace('/\s+/', '', (string) $raw) ?? '';

        if ($raw === '' || strlen($raw) > self::MAX_LENGTH) {
            return null;
        }

        $i = 0;

        try {
            $tree = self::parseList($raw, $i, 0);
        } catch (\Throwable $e) {
            return null;
        }

        if ($i !== strlen($raw) || $tree === []) {
            return null;
        }

        return $tree;
    }

    /**
     * Keeps only the selected keys. Lists are filtered item by item.
     * Keys that do not exist are skipped.
     */
    public static function apply(mixed $data, array $tree): mixed
    {
        if (!is_array($data)) {
            return $data;
        }

        if (array_is_list($data)) {
            return array_map(fn ($item) => self::apply($item, $tree), $data);
        }

        $out = [];

        foreach ($tree as $key => $sub) {
            if (!array_key_exists($key, $data)) {
                continue;
            }

            $out[$key] = $sub === null ? $data[$key] : self::apply($data[$key], $sub);
        }

        return $out === [] ? new \stdClass() : $out;
    }

    /**
     * True when the client wants this field (dot path, e.g. "technician.services").
     * No selection at all means "everything", so the answer is true.
     * Used to skip database work for data the client did not ask for.
     */
    public static function wants(?array $tree, string $path): bool
    {
        if ($tree === null) {
            return true;
        }

        foreach (explode('.', $path) as $segment) {
            if (!is_array($tree)) {
                return true; // a parent was selected whole
            }

            if (!array_key_exists($segment, $tree)) {
                return false;
            }

            $tree = $tree[$segment];
        }

        return true;
    }

    private static function parseList(string $s, int &$i, int $depth): array
    {
        if ($depth > self::MAX_DEPTH) {
            throw new \InvalidArgumentException('Selection is too deep.');
        }

        $tree = [];
        $len  = strlen($s);

        while ($i < $len) {
            $start = $i;
            while ($i < $len && (ctype_alnum($s[$i]) || $s[$i] === '_')) {
                $i++;
            }

            if ($i === $start) {
                throw new \InvalidArgumentException('Field name expected.');
            }

            $name = substr($s, $start, $i - $start);

            if ($i < $len && $s[$i] === '(') {
                $i++;
                $sub = self::parseList($s, $i, $depth + 1);

                if ($i >= $len || $s[$i] !== ')') {
                    throw new \InvalidArgumentException('Missing ")".');
                }

                $i++;
                $tree[$name] = $sub;
            } else {
                $tree[$name] = null;
            }

            if ($i < $len && $s[$i] === ',') {
                $i++;
                continue;
            }

            break;
        }

        return $tree;
    }
}