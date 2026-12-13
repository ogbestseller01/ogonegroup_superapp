<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Support\FieldSelector;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Response;

class BaseApiController extends Controller
{
    // ──────────────────────────────────────────────
    // GRAPHQL-LIKE FIELD SELECTION (new, optional)
    //
    // The app may send  ?_fields=user(id,name),roles,token
    // (query string, JSON body, or header  X-Fields).
    // Without it every response is exactly the same as before,
    // so the deployed app keeps working.
    // ──────────────────────────────────────────────

    /** Parsed selection for this request, or null when the app sent none. */
    protected function fieldsTree(): ?array
    {
        $request = request();

        if ($request->attributes->has('_fields_tree')) {
            return $request->attributes->get('_fields_tree');
        }

        $raw  = $request->input('_fields', $request->header('X-Fields'));
        $tree = is_string($raw) ? FieldSelector::parse($raw) : null;

        $request->attributes->set('_fields_tree', $tree);

        return $tree;
    }

    /**
     * Use inside controllers to skip queries for data the app did not ask for:
     *   if ($this->wantsField('technician.services')) { ... load ... }
     * True when no selection was sent.
     */
    protected function wantsField(string $path): bool
    {
        return FieldSelector::wants($this->fieldsTree(), $path);
    }

    /** Keeps only the requested keys of $data. Returns $data untouched when no selection. */
    protected function selectFields(mixed $data): mixed
    {
        $tree = $this->fieldsTree();

        if ($tree === null || $data === null || is_scalar($data)) {
            return $data;
        }

        $json = json_encode($data);
        if ($json === false) {
            return $data;
        }

        $array = json_decode($json, true);
        if (!is_array($array)) {
            return $data;
        }

        return FieldSelector::apply($array, $tree);
    }

    // ──────────────────────────────────────────────
    // RESPONSES
    // ──────────────────────────────────────────────

    /**
     * Return a successful JSON response.
     *
     * @param mixed $data
     * @param string $message
     * @param int $code
     * @return JsonResponse
     */
    protected function successResponse($data = null, string $message = 'Success', int $code = Response::HTTP_OK): JsonResponse
    {
        return response()->json([
            'status' => 'success',
            'message' => $message,
            'data' => $this->selectFields($data),
        ], $code);
    }

    /**
     * Return a 201 Created response.
     *
     * @param mixed $data
     * @param string $message
     * @return JsonResponse
     */
    protected function created($data = null, string $message = 'Resource created'): JsonResponse
    {
        return $this->successResponse($data, $message, Response::HTTP_CREATED);
    }

    /**
     * Return a 400 Bad Request response.
     *
     * @param string $message
     * @return JsonResponse
     */
    protected function badRequest(string $message = 'Bad request'): JsonResponse
    {
        return response()->json(['status' => 'error', 'message' => $message], Response::HTTP_BAD_REQUEST);
    }

    /**
     * Return a 401 Unauthorized response.
     *
     * @param string $message
     * @return JsonResponse
     */
    protected function unauthorized(string $message = 'Unauthorized'): JsonResponse
    {
        return response()->json(['status' => 'error', 'message' => $message], Response::HTTP_UNAUTHORIZED);
    }

    /**
     * Return a 403 Forbidden response.
     *
     * @param string $message
     * @return JsonResponse
     */
    protected function forbidden(string $message = 'Forbidden'): JsonResponse
    {
        return response()->json(['status' => 'error', 'message' => $message], Response::HTTP_FORBIDDEN);
    }

    /**
     * Return a 404 Not Found response.
     *
     * @param string $message
     * @return JsonResponse
     */
    protected function notFound(string $message = 'Not found'): JsonResponse
    {
        return response()->json(['status' => 'error', 'message' => $message], Response::HTTP_NOT_FOUND);
    }

    /**
     * Return a 500 Internal Server Error response.
     *
     * @param string $message
     * @return JsonResponse
     */
    protected function serverError(string $message = 'Server error'): JsonResponse
    {
        return response()->json(['status' => 'error', 'message' => $message], Response::HTTP_INTERNAL_SERVER_ERROR);
    }

    /**
     * Check if the current user has a specific permission.
     * If no user is authenticated, abort with 401.
     * If the user lacks the permission, abort with 403.
     *
     * @param string $permission
     * @return void
     */
    protected function checkPermission(string $permission): void
    {
        $user = auth()->user();

        // If there is no authenticated user, respond with 401
        if (!$user) {
            abort(Response::HTTP_UNAUTHORIZED, 'Unauthenticated.');
        }

        // If the user does not have the required permission, respond with 403
        if (!$user->can($permission)) {
            abort(Response::HTTP_FORBIDDEN, 'Missing permission: ' . $permission);
        }
    }

    /**
     * Return a generic error response (default 422 Unprocessable Entity).
     *
     * @param string $message
     * @param int $code
     * @return JsonResponse
     */
    protected function errorResponse(string $message, int $code = Response::HTTP_UNPROCESSABLE_ENTITY): JsonResponse
    {
        return response()->json([
            'status' => 'error',
            'message' => $message,
        ], $code);
    }
}