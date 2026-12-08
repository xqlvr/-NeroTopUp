<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Mail\OtpMail;
use App\Models\AuditLog;
use App\Models\OtpCode;
use App\Models\User;
use App\Services\OtpService;
use App\Services\TokenService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\Str;
use Throwable;

class AuthController extends Controller
{
    public function __construct(private OtpService $otp, private TokenService $tokens)
    {
    }

    private function err(string $code, string $message, int $status, array $extra = []): JsonResponse
    {
        return response()->json(['error' => ['code' => $code, 'message' => $message] + $extra], $status);
    }

    /** @param array<int, array{0: string, 1: array{max: int, decay: int}}> $limits */
    private function limited(array $limits): ?JsonResponse
    {
        foreach ($limits as [$key, $cfg]) {
            if (RateLimiter::tooManyAttempts($key, $cfg['max'])) {
                $s = RateLimiter::availableIn($key);

                return $this->err('rate_limited', 'Terlalu banyak percobaan. Coba lagi nanti.', 429, ['retry_after' => $s])
                    ->header('Retry-After', (string) $s);
            }
        }

        return null;
    }

    private function hit(array $limits): void
    {
        foreach ($limits as [$key, $cfg]) {
            RateLimiter::hit($key, $cfg['decay']);
        }
    }

    protected function userArr(User $u): array
    {
        return ['id' => $u->id, 'email' => $u->email, 'name' => $u->name, 'role' => $u->role];
    }

    public function requestOtp(Request $request): JsonResponse
    {
        $request->merge(['email' => Str::lower(trim((string) $request->input('email')))]);
        $email = $request->validate(['email' => ['required', 'email:rfc', 'max:190']])['email'];

        if (! $this->otp->mailerIsSafe()) {
            Log::critical('OTP tidak dikirim: MAIL_MAILER tidak aman untuk produksi (log/array).');

            return $this->err('mail_not_configured', 'Layanan email belum dikonfigurasi.', 503);
        }

        $limits = [
            ['otp:req:email:'.sha1($email), config('nerofy.otp.request_per_email')],
            ['otp:req:ip:'.$request->ip(), config('nerofy.otp.request_per_ip')],
        ];
        if ($r = $this->limited($limits)) {
            return $r;
        }
        $this->hit($limits);

        $ttl = (int) config('nerofy.otp.ttl_minutes');
        $code = $this->otp->issue($email, $request->ip());
        try {
            Mail::to($email)->send(new OtpMail($code, $ttl));
        } catch (Throwable $e) {
            // Jangan log pesan/transkrip SMTP (bisa memuat isi email = kode). Catat jenis galat saja.
            OtpCode::where('email', $email)->whereNull('consumed_at')->update(['consumed_at' => now()]);
            Log::error('otp.mail_failed', ['email_sha1' => sha1($email), 'exception' => get_class($e)]);

            return $this->err('mail_failed', 'Email gagal dikirim. Coba lagi.', 503);
        }

        return response()->json(['message' => 'Kode verifikasi dikirim ke email Anda.', 'expires_in' => $ttl * 60], 202);
    }

    public function verifyOtp(Request $request): JsonResponse
    {
        $request->merge(['email' => Str::lower(trim((string) $request->input('email')))]);
        $data = $request->validate([
            'email' => ['required', 'email:rfc', 'max:190'],
            'code' => ['required', 'digits:6'],
            'name' => ['nullable', 'string', 'min:2', 'max:60'],
            'device_name' => ['nullable', 'string', 'max:60'],
        ]);
        $email = $data['email'];

        $limits = [
            ['otp:ver:email:'.sha1($email), config('nerofy.otp.verify_per_email')],
            ['otp:ver:ip:'.$request->ip(), config('nerofy.otp.verify_per_ip')],
        ];
        if ($r = $this->limited($limits)) {
            return $r;
        }
        $this->hit($limits);

        return DB::transaction(function () use ($data, $email, $request) {
            $otp = OtpCode::where('email', $email)->whereNull('consumed_at')->latest('id')->lockForUpdate()->first();
            if (! $otp) {
                return $this->err('otp_invalid', 'Kode salah atau sudah dipakai.', 422);
            }
            if ($otp->expires_at->isPast()) {
                return $this->err('otp_expired', 'Kode sudah kedaluwarsa. Minta kode baru.', 422);
            }
            if ($otp->attempts >= (int) config('nerofy.otp.max_attempts')) {
                return $this->err('otp_locked', 'Terlalu banyak kode salah. Minta kode baru.', 429);
            }
            if (! hash_equals($otp->code_hash, $this->otp->hash($email, $data['code']))) {
                $otp->increment('attempts');

                return $this->err('otp_invalid', 'Kode salah atau sudah dipakai.', 422);
            }

            $user = User::where('email', $email)->first();
            if (! $user) {
                if (blank($data['name'] ?? null)) {
                    // Kode masih berlaku: klien cukup mengirim ulang dengan nama.
                    return $this->err('name_required', 'Login pertama: nama wajib diisi.', 422);
                }
                $user = User::create(['email' => $email, 'name' => trim($data['name']), 'role' => 'customer']);
                AuditLog::record('auth.register', $user->id, [], $request->ip());
            }

            $otp->update(['consumed_at' => now()]);
            $user->update(['last_login_at' => now(), 'email_verified_at' => $user->email_verified_at ?? now()]);
            AuditLog::record('auth.login', $user->id, [], $request->ip());

            return response()->json([
                'user' => $this->userArr($user),
                'tokens' => $this->tokens->issue($user, $data['device_name'] ?? null, $request),
            ]);
        });
    }

    public function refresh(Request $request): JsonResponse
    {
        $data = $request->validate([
            'refresh_token' => ['required', 'string', 'size:64'],
            'device_name' => ['nullable', 'string', 'max:60'],
        ]);
        $res = $this->tokens->rotate($data['refresh_token'], $data['device_name'] ?? null, $request);
        if (isset($res['error'])) {
            return $this->err($res['error'], $res['error'] === 'refresh_reused'
                ? 'Token dipakai ulang. Semua sesi pada rantai ini dicabut; silakan masuk lagi.'
                : 'Token tidak valid atau kedaluwarsa.', 401);
        }

        return response()->json(['tokens' => $res['tokens']]);
    }

    public function logout(Request $request)
    {
        $this->tokens->revokeByAccessToken($request->user()->currentAccessToken());

        return response()->noContent();
    }

    public function me(Request $request): JsonResponse
    {
        return response()->json(['user' => $this->userArr($request->user())]);
    }

    public function updateMe(Request $request): JsonResponse
    {
        $data = $request->validate(['name' => ['required', 'string', 'min:2', 'max:60']]);
        $request->user()->update(['name' => trim($data['name'])]);

        return response()->json(['user' => $this->userArr($request->user()->fresh())]);
    }
}
