<?php

return [
    'payment_driver' => env('PAYMENT_DRIVER', 'mock'),
    'supplier_driver' => env('SUPPLIER_DRIVER', 'mock'),

    'otp' => [
        'ttl_minutes' => (int) env('OTP_TTL_MINUTES', 5),
        'max_attempts' => 5,
        // Batas permintaan kode: per email DAN per IP (max percobaan per decay detik)
        'request_per_email' => ['max' => (int) env('OTP_REQ_EMAIL_MAX', 3), 'decay' => (int) env('OTP_REQ_EMAIL_DECAY', 900)],
        'request_per_ip' => ['max' => (int) env('OTP_REQ_IP_MAX', 10), 'decay' => (int) env('OTP_REQ_IP_DECAY', 3600)],
        'verify_per_email' => ['max' => 10, 'decay' => 600],
        'verify_per_ip' => ['max' => 30, 'decay' => 600],
    ],

    'tokens' => [
        // Access token BERUMUR PENDEK. Jangan dinaikkan tanpa alasan kuat (ada tes yang menjaganya <= 30).
        'access_ttl_minutes' => (int) env('ACCESS_TOKEN_TTL_MINUTES', 15),
        'refresh_ttl_days' => (int) env('REFRESH_TOKEN_TTL_DAYS', 30),
        // Jendela toleransi: refresh ulang dengan token lama dalam N detik mengembalikan hasil yang sama
        // (jaringan putus / permintaan paralel). Di luar jendela = pemakaian ulang -> rantai dicabut.
        'refresh_grace_seconds' => (int) env('REFRESH_GRACE_SECONDS', 15),
    ],
];
