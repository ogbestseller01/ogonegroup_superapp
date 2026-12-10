<?php

return [

    'location' => [
        'pending' => 'Tayari una ombi la kubadili eneo linalosubiri idhini.',
        'blocked' => 'Eneo hili lilikataliwa awali na haliwezi kuwekwa kwenye akaunti yako.',
        'same'    => 'Hili tayari ni eneo lako la sasa.',
        'geocode' => 'Hatukuweza kupata eneo hilo. Tafadhali lichague kwenye ramani.',
        'outside' => 'Tafadhali chagua eneo lililopo ndani ya Tanzania.',
        'sent'    => 'Ombi limetumwa. Eneo litabadilika baada ya msimamizi kuidhinisha.',
    ],

    'service' => [
        'no_profile'        => 'Wasifu wa fundi haujapatikana.',
        'pending_exists'    => 'Tayari una ombi la kubadili huduma linalosubiri idhini.',
        'no_change'         => 'Hujabadilisha huduma yoyote.',
        'blocked'           => 'Huduma hizi zilikataliwa kwenye akaunti yako na haziwezi kuongezwa: ',
        'submitted'         => 'Ombi lako limetumwa kwa msimamizi kwa idhini.',
        'reason_required'   => 'Eleza sababu ya mabadiliko.',
        'reason_length'     => 'Sababu iwe na herufi 10 hadi 1000.',
        'services_required' => 'Chagua angalau huduma moja sahihi.',
    ],

    'push' => [
        'location' => [
            'approved' => [
                'title' => 'Eneo limeidhinishwa ✅',
                'body'  => 'Eneo lako jipya (:area) limeidhinishwa. Wasifu wako sasa unalionyesha.',
            ],
            'rejected' => [
                'title' => 'Ombi la eneo limekataliwa ❌',
                'body'  => 'Ombi lako la kubadili eneo kuwa :area limekataliwa. Gusa kuona sababu.',
            ],
        ],
        'service' => [
            'approved' => [
                'title' => 'Huduma imeidhinishwa ✅',
                'body'  => 'Mabadiliko ya huduma zako yameidhinishwa. Wasifu wako sasa unaonyesha huduma zako mpya.',
            ],
            'rejected' => [
                'title' => 'Mabadiliko ya huduma yamekataliwa ❌',
                'body'  => 'Ombi lako la kubadili huduma limekataliwa. Gusa kuona sababu.',
            ],
        ],
    ],

];