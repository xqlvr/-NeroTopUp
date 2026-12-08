<?php

return [
    // Game yang diaktifkan saat PERTAMA kali diimpor. Game yang sudah ada tidak pernah diubah statusnya
    // oleh importer. Sesuaikan dengan produk supplier lalu aktifkan sisanya lewat panel admin.
    'active' => [
        'mobilelegends', 'freefire', 'pubgmobile', 'genshinimpact', 'honorofkings', 'valorant',
        'callofdutymobile', 'honkaistarrail', 'roblox', 'clashofclans', 'brawlstars',
        'zenlesszonezero', 'deltaforce', 'efootball', 'googleplaygiftcard',
    ],
    // Margin awal (%) untuk memperkirakan cost_price dari harga jual prototype. ESTIMASI:
    // ditimpa oleh sinkron supplier (Tahap 4). JANGAN dipakai untuk laporan laba sungguhan.
    'default_margin_percent' => 7.0,
];
