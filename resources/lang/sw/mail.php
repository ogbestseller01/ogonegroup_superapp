<?php

return [

    'section'  => 'Taarifa',
    'greeting' => 'Habari :name,',
    'footer'   => 'Huu ni ujumbe wa moja kwa moja kutoka Nearby Fundi.',

    'rows' => [
        'job_number' => 'Namba ya kazi',
        'service'    => 'Huduma',
        'customer'   => 'Mteja',
        'fundi'      => 'Fundi',
        'phone'      => 'Simu',
    ],

    'otp' => [
        'both'             => 'Msimbo wa uthibitisho umetumwa kwenye simu yako (:phone) na barua pepe yako (:email).',
        'sms_only'         => 'Msimbo wa uthibitisho umetumwa kwa SMS kwenda :phone.',
        'sms_email_failed' => 'Msimbo umetumwa kwa SMS kwenda :phone, lakini hatukuweza kuutuma kwenye barua pepe yako (:email).',
        'email_only'       => 'Msimbo wa uthibitisho umetumwa kwenye barua pepe yako (:email).',
        'email_sms_failed' => 'Hatukuweza kutuma SMS kwenda :phone, lakini msimbo umetumwa kwenye barua pepe yako (:email).',
        'none'             => 'Hatukuweza kutuma msimbo kwa SMS wala barua pepe. Tafadhali tumia chaguo la kutuma tena.',
    ],

    'job_started' => [
        'subject' => 'Kazi mpya imeanza: :job',
        'title'   => 'Kazi mpya imeanza',
        'intro'   => ':customer ameanzisha kazi :job.',
    ],

    'job_code' => [
        'subject'    => 'Msimbo wa kukamilisha kazi (:job)',
        'title'      => 'Msimbo wa kukamilisha kazi',
        'intro'      => 'Tumia msimbo huu kuthibitisha kuwa kazi :job imekamilika. Mpe fundi wako tu kazi ikiisha.',
        'code_label' => 'Msimbo wa kukamilisha',
        'note'       => 'Msimbo unaisha baada ya dakika 10. Usiutoe kabla kazi haijaisha.',
    ],

    'job_completed_fundi' => [
        'subject' => 'Kazi imekamilika: :job',
        'title'   => 'Kazi imekamilika',
        'intro'   => 'Kazi :job imewekwa kuwa imekamilika.',
    ],

    'job_completed_customer' => [
        'subject' => 'Kazi imekamilika: :job',
        'title'   => 'Kazi imekamilika',
        'intro'   => 'Kazi :job imethibitishwa kukamilika. Asante kwa kutumia Nearby Fundi.',
    ],

];