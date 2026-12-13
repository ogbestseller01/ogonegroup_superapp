<?php

namespace App\Http\Controllers\Api;

use App\Models\Job;
use App\Models\ServiceRequest;
use App\Services\ReverseGeocodingService;
use Illuminate\Http\Request;

/** Where is the customer? Used by the job cards and request cards. */
class CustomerPlaceController extends BaseApiController
{
    // GET /api/v4/requests/{id}/place
    public function forRequest(Request $request, $id, ReverseGeocodingService $geo)
    {
        $sr = ServiceRequest::find($id);

        if (!$sr || !$this->allowed($request->user(), $sr->customer_id, $sr->technician_id)) {
            return $this->notFound('Request not found.');
        }

        return $this->place($request, $sr, $geo);
    }

    // GET /api/v4/jobs/{id}/place
    public function forJob(Request $request, $id, ReverseGeocodingService $geo)
    {
        $job = Job::with('request')->find($id);

        if (!$job || !$this->allowed($request->user(), $job->customer_id, $job->technician_id)) {
            return $this->notFound('Job not found.');
        }

        return $this->place($request, $job->request, $geo);
    }

    private function allowed($user, $customerId, $technicianId): bool
    {
        if (!$user) {
            return false;
        }
        if ((int) $user->id === (int) $customerId) {
            return true;
        }
        if ($user->hasRole('FUNDI') && $user->technician
            && (int) $user->technician->id === (int) $technicianId) {
            return true;
        }

        return $user->can('requests.view') || $user->can('jobs.view');
    }

    private function place(Request $request, ?ServiceRequest $sr, ReverseGeocodingService $geo)
    {
        if (!$sr || $sr->latitude === null || $sr->longitude === null) {
            return $this->successResponse(['has_location' => false]);
        }

        $lat = (float) $sr->latitude;
        $lng = (float) $sr->longitude;

        return $this->successResponse([
            'has_location' => true,
            'lat'          => $lat,
            'lng'          => $lng,
            'place'        => $geo->name($lat, $lng, $request->user()->locale === 'sw' ? 'sw' : 'en'),
        ]);
    }
}
