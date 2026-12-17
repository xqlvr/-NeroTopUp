<?php

return [
    // Midtrans SANDBOX saja sampai Tahap 4. Kunci diisi di backend/.env (TIDAK pernah di Git).
    'midtrans' => [
        'server_key' => env('MIDTRANS_SERVER_KEY'),
        // Sejak 28 Okt 2026 tanda tangan webhook memakai "Signature Secret Key"; bila kosong dipakai Server Key.
        'signature_secret' => env('MIDTRANS_SIGNATURE_SECRET'),
        'base_url' => env('MIDTRANS_BASE_URL', 'https://api.sandbox.midtrans.com'),
    ],
];
