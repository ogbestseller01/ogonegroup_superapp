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
            'approved' => [
                'title' => 'Location approved ✅',
                'body'  => 'Your new location (:area) has been approved. Your profile now shows it.',
            ],
            'rejected' => [
                'title' => 'Location change rejected ❌',
                'body'  => 'Your request to change location to :area was rejected. Tap to see why.',
            ],
        ],
        'service' => [
            'approved' => [
                'title' => 'Service approved ✅',
                'body'  => 'Your service change has been approved. Your profile now shows your updated services.',
            ],
            'rejected' => [
                'title' => 'Service change rejected ❌',
                'body'  => 'Your service change request was rejected. Tap to see why.',
            ],
        ],
    ],

];