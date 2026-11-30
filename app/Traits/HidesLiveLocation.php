<?php

namespace App\Traits;

/** Keeps live GPS out of JSON. Add to the Technician model. */
trait HidesLiveLocation
{
    public function initializeHidesLiveLocation(): void
    {
        $this->makeHidden(['live_latitude', 'live_longitude', 'live_location_updated_at']);
    }
}
