<?php

return [

    'location' => [
        'pending' => 'You already have a location change waiting for approval.',
        'blocked' => 'This location was rejected before and cannot be set on your account.',
        'same'    => 'This is already your current location.',
        'geocode' => 'We could not find that area. Please pick it on the map.',
        'outside' => 'Please choose a location inside Tanzania.',
        'sent'    => 'Location change sent. It will update after admin approval.',
    ],

    'service' => [
        'no_profile'        => 'Technician profile not found.',
        'pending_exists'    => 'You already have a service change waiting for approval.',
        'no_change'         => 'You have not changed any service.',
        'blocked'           => 'These services were rejected for your account and cannot be added: ',
        'submitted'         => 'Your request was submitted for admin approval.',
        'reason_required'   => 'Give a reason for the change.',
        'reason_length'     => 'The reason must be 10 to 1000 characters.',
        'services_required' => 'Select at least one valid service.',
    ],

    'push' => [
        'location' => [
            'received' => [
                'title' => 'Request received ✅',
                'body'  => 'Your location change request (:area) was received and is waiting for admin approval. Log in to the app for more details.',
            ],
            'approved' => [
                'title' => 'Location approved ✅',
                'body'  => 'Your new location (:area) has been approved. Log in to the app for more details.',
            ],
            'rejected' => [
                'title' => 'Location change rejected ❌',
                'body'  => 'Your request to change location to :area was rejected. Log in to the app for more details.',
            ],
        ],
        'service' => [
            'received' => [
                'title' => 'Request received ✅',
                'body'  => 'Your service change request was received and is waiting for admin approval. Log in to the app for more details.',
            ],
            'approved' => [
                'title' => 'Service approved ✅',
                'body'  => 'Your service change has been approved. Log in to the app for more details.',
            ],
            'rejected' => [
                'title' => 'Service change rejected ❌',
                'body'  => 'Your service change request was rejected. Log in to the app for more details.',
            ],
        ],
    ],

];