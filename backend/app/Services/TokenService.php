<?php

namespace App\Services;

use App\Models\AuditLog;
use App\Models\RefreshToken;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Crypt;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Laravel\Sanctum\PersonalAccessToken;

/**
 * Access token = Sanctum (umur pendek). Refresh token = acak 64 karakter, DISIMPAN SEBAGAI HASH (sha256),
 * berputar tiap dipakai. Pemakaian ulang token lama DI DALAM jendela toleransi (default 15 dtk) mengembalikan
 * hasil yang sama; di luar jendela seluruh rantai (family) dicabut dan dicatat di audit_logs.
 */
class TokenService
{
    public function issue(User $user, ?string $device, Request $request, ?string $familyId = null, ?int $parentId = null): array
    {
        $accessExp = now()->addMinutes((int) config('nerofy.tokens.access_ttl_minutes'));
        $refreshExp = now()->addDays((int) config('nerofy.tokens.refresh_ttl_days'));
        $access = $user->createToken($device ?: 'app', ['*'], $accessExp);
        $plain = Str::random(64);

        RefreshToken::create([
            'user_id' => $user->id,
            'family_id' => $familyId ?? (string) Str::uuid(),
            'parent_id' => $parentId,
            'token_hash' => hash('sha256', $plain),
            'access_token_id' => $access->accessToken->id,
            'expires_at' => $refreshExp,
            'ip' => $request->ip(),
            'user_agent' => Str::limit((string) $request->userAgent(), 250, ''),
        ]);

        return [
            'token_type' => 'Bearer',
            'access_token' => $access->plainTextToken,
            'access_expires_at' => $accessExp->toIso8601String(),
            'refresh_token' => $plain,
            'refresh_expires_at' => $refreshExp->toIso8601String(),
        ];
    }

    /** @return array{error: string}|array{tokens: array, replayed?: bool} */
    public function rotate(string $plain, ?string $device, Request $request): array
    {
        return DB::transaction(function () use ($plain, $device, $request) {
            $rt = RefreshToken::where('token_hash', hash('sha256', $plain))->lockForUpdate()->first();
            if (! $rt || $rt->revoked_at) {
                return ['error' => 'refresh_invalid'];
            }
            if ($rt->used_at) {
                $grace = (int) config('nerofy.tokens.refresh_grace_seconds');
                if ($rt->rotated_payload && $rt->used_at->gt(now()->subSeconds($grace))) {
                    // Di dalam jendela toleransi (jaringan putus / permintaan paralel): hasil yang SAMA, bukan serangan.
                    AuditLog::record('auth.refresh_replay', $rt->user_id, ['family' => $rt->family_id], $request->ip());

                    return ['tokens' => json_decode(Crypt::decryptString($rt->rotated_payload), true), 'replayed' => true];
                }
                // Di luar jendela: pemakaian ulang token lama -> cabut seluruh rantai.
                $this->revokeFamily($rt->family_id);
                AuditLog::record('auth.refresh_reuse', $rt->user_id, ['family' => $rt->family_id], $request->ip());

                return ['error' => 'refresh_reused'];
            }
            if ($rt->expires_at->isPast()) {
                return ['error' => 'refresh_invalid'];
            }

            $rt->update(['used_at' => now()]);
            PersonalAccessToken::whereKey($rt->access_token_id)->delete();
            $tokens = $this->issue($rt->user, $device, $request, $rt->family_id, $rt->id);
            $rt->update(['rotated_payload' => Crypt::encryptString(json_encode($tokens))]);

            return ['tokens' => $tokens];
        });
    }

    public function revokeFamily(string $familyId): void
    {
        $ids = RefreshToken::where('family_id', $familyId)->pluck('access_token_id')->filter()->all();
        PersonalAccessToken::whereIn('id', $ids)->delete();
        RefreshToken::where('family_id', $familyId)->whereNull('revoked_at')->update(['revoked_at' => now()]);
        RefreshToken::where('family_id', $familyId)->update(['rotated_payload' => null]);
    }

    public function revokeByAccessToken(PersonalAccessToken $token): void
    {
        $rt = RefreshToken::where('access_token_id', $token->id)->first();
        $rt ? $this->revokeFamily($rt->family_id) : $token->delete();
    }
}
