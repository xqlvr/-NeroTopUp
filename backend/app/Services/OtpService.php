<?php

namespace App\Services;

use App\Models\OtpCode;

class OtpService
{
    /** HMAC dengan APP_KEY: kode tidak pernah disimpan sebagai teks biasa. */
    public function hash(string $email, string $code): string
    {
        return hash_hmac('sha256', $email.'|'.$code, (string) config('app.key'));
    }

    /**
     * Kode OTP tidak boleh sampai ke log. Di produksi, mailer log/array ditolak, juga bila tersembunyi
     * di dalam failover/roundrobin.
     */
    public function mailerIsSafe(): bool
    {
        if (! app()->isProduction()) {
            return true;
        }
        $queue = [(string) config('mail.default')];
        $seen = [];
        while ($queue) {
            $name = array_shift($queue);
            if (isset($seen[$name])) {
                continue;
            }
            $seen[$name] = true;
            $transport = (string) config("mail.mailers.$name.transport", $name);
            if (in_array($name, ['log', 'array'], true) || in_array($transport, ['log', 'array'], true)) {
                return false;
            }
            if (in_array($transport, ['failover', 'roundrobin'], true)) {
                $queue = array_merge($queue, (array) config("mail.mailers.$name.mailers", []));
            }
        }

        return true;
    }

    /** Menerbitkan kode baru dan membatalkan kode lama yang belum dipakai. */
    public function issue(string $email, ?string $ip): string
    {
        OtpCode::where('email', $email)->whereNull('consumed_at')->update(['consumed_at' => now()]);
        $code = str_pad((string) random_int(0, 999999), 6, '0', STR_PAD_LEFT);
        OtpCode::create([
            'email' => $email,
            'code_hash' => $this->hash($email, $code),
            'expires_at' => now()->addMinutes((int) config('nerofy.otp.ttl_minutes')),
            'ip' => $ip,
        ]);

        return $code;
    }
}
