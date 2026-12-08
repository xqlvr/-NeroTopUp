<?php

namespace App\Console\Commands;

use App\Models\OtpCode;
use App\Models\RefreshToken;
use Illuminate\Console\Command;

class NerofyPrune extends Command
{
    protected $signature = 'nerofy:prune';
    protected $description = 'Hapus OTP dan refresh token yang sudah lama kedaluwarsa';

    public function handle(): int
    {
        $cut = now()->subDay();
        $a = OtpCode::where('expires_at', '<', $cut)->delete();
        $b = RefreshToken::where('expires_at', '<', $cut)->delete();
        // Payload jendela toleransi tidak perlu hidup lebih dari beberapa detik.
        RefreshToken::whereNotNull('rotated_payload')->where('used_at', '<', now()->subMinute())->update(['rotated_payload' => null]);
        $this->info("Dihapus: $a OTP, $b refresh token.");

        return self::SUCCESS;
    }
}
