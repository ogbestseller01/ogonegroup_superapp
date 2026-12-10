<?php

return [

    'section'  => 'Notification',
    'greeting' => 'Hello :name,',
    'footer'   => 'This is an automatic message from Nearby Fundi.',

    'rows' => [
        'job_number' => 'Job number',
        'service'    => 'Service',
        'customer'   => 'Customer',
        'fundi'      => 'Fundi',
        'phone'      => 'Phone',
    ],

    // Shown to the user after sign-up / resend / forgot password
    'otp' => [
        'both'             => 'A verification code has been sent to your phone (:phone) and your email (:email).',
        'sms_only'         => 'A verification code has been sent by SMS to :phone.',
        'sms_email_failed' => 'The code was sent by SMS to :phone, but we could not send it to your email (:email).',
        'email_only'       => 'A verification code has been sent to your email (:email).',
        'email_sms_failed' => 'We could not send the SMS to :phone, but the code was sent to your email (:email).',
        'none'             => 'We could not deliver the verification code by SMS or email. Please use the resend option.',
    ],

    'job_started' => [
        'subject' => 'New job started: :job',
        'title'   => 'New job started',
        'intro'   => ':customer started job :job.',
    ],

    'job_code' => [
        'subject'    => 'Your job completion code (:job)',
        'title'      => 'Job completion code',
        'intro'      => 'Use this code to confirm that job :job is completed. Give it to your fundi only when the work is finished.',
        'code_label' => 'Completion code',
        'note'       => 'The code expires in 10 minutes. Never share it before the work is done.',
    ],

    'job_completed_fundi' => [
        'subject' => 'Job completed: :job',
        'title'   => 'Job completed',
        'intro'   => 'Job :job has been marked as completed.',
    ],

    'job_completed_customer' => [
        'subject' => 'Job completed: :job',
        'title'   => 'Job completed',
        'intro'   => 'Job :job has been confirmed complete. Thank you for using Nearby Fundi.',
    ],

];