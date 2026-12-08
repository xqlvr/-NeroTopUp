<?php

namespace Tests\Feature;

use App\Models\AuditLog;
use App\Models\RefreshToken;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Mail;
use Laravel\Sanctum\PersonalAccessToken;
use Tests\Support\AuthHelpers;
use Tests\TestCase;

class RefreshTokenTest extends TestCase
{
    use AuthHelpers, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        Mail::fake();
    }

    private function refresh(string $token)
    {
        return $this->postJson('/api/v1/auth/refresh', ['refresh_token' => $token]);
    }

    public function test_refresh_rotates_both_tokens(): void
    {
        $t1 = $this->login();
        $t2 = $this->refresh($t1['refresh_token'])->assertOk()->json('tokens');
        $this->assertNotSame($t1['refresh_token'], $t2['refresh_token']);
        $this->assertNotSame($t1['access_token'], $t2['access_token']);
        $this->assertSame(2, RefreshToken::count());
        $this->assertSame(1, RefreshToken::whereNotNull('used_at')->count());
        $this->assertSame(1, RefreshToken::distinct('family_id')->count('family_id'));
    }

    public function test_refresh_tokens_are_stored_as_hash(): void
    {
        $t = $this->login();
        $this->assertDatabaseMissing('refresh_tokens', ['token_hash' => $t['refresh_token']]);
        $this->assertDatabaseHas('refresh_tokens', ['token_hash' => hash('sha256', $t['refresh_token'])]);
    }

    public function test_reusing_an_old_refresh_token_revokes_the_whole_chain(): void
    {
        $t1 = $this->login();
        $t2 = $this->refresh($t1['refresh_token'])->assertOk()->json('tokens');
        $t3 = $this->refresh($t2['refresh_token'])->assertOk()->json('tokens');

        $this->travel(16)->seconds(); // lewat jendela toleransi 15 detik
        $this->refresh($t1['refresh_token'])->assertStatus(401)->assertJsonPath('error.code', 'refresh_reused');

        $this->refresh($t3['refresh_token'])->assertStatus(401)->assertJsonPath('error.code', 'refresh_invalid');
        $this->assertSame(0, RefreshToken::whereNull('revoked_at')->count());
        $this->assertSame(0, PersonalAccessToken::count());
        $this->assertTrue(AuditLog::where('action', 'auth.refresh_reuse')->exists());
    }

    public function test_other_devices_are_not_affected_by_a_chain_revocation(): void
    {
        $a = $this->login('multi@example.com', 'Multi');
        $code = $this->otpCode('multi@example.com');
        $b = $this->postJson('/api/v1/auth/otp/verify', ['email' => 'multi@example.com', 'code' => $code])->assertOk()->json('tokens');

        $this->refresh($a['refresh_token'])->assertOk();
        $this->travel(16)->seconds();
        $this->refresh($a['refresh_token'])->assertStatus(401);
        $this->refresh($b['refresh_token'])->assertOk();
    }

    public function test_expired_refresh_token_is_rejected(): void
    {
        $t = $this->login();
        $this->travel(31)->days();
        $this->refresh($t['refresh_token'])->assertStatus(401)->assertJsonPath('error.code', 'refresh_invalid');
    }

    public function test_unknown_refresh_token_is_rejected(): void
    {
        $this->refresh(str_repeat('a', 64))->assertStatus(401)->assertJsonPath('error.code', 'refresh_invalid');
        $this->postJson('/api/v1/auth/refresh', ['refresh_token' => 'pendek'])->assertStatus(422);
    }

    public function test_old_access_token_stops_working_after_rotation(): void
    {
        $t1 = $this->login();
        $this->withToken($t1['access_token'])->getJson('/api/v1/me')->assertOk();
        $this->refresh($t1['refresh_token'])->assertOk();
        $this->freshGuards();
        $this->withToken($t1['access_token'])->getJson('/api/v1/me')->assertStatus(401)->assertJsonPath('error.code', 'unauthenticated');
    }

    public function test_me_requires_authentication(): void
    {
        $this->getJson('/api/v1/me')->assertStatus(401);
    }

    public function test_me_and_update_name(): void
    {
        $t = $this->login('me@example.com', 'Lama');
        $this->withToken($t['access_token'])->getJson('/api/v1/me')->assertOk()->assertJsonPath('user.email', 'me@example.com');
        $this->withToken($t['access_token'])->patchJson('/api/v1/me', ['name' => 'Baru'])->assertOk()->assertJsonPath('user.name', 'Baru');
    }

    public function test_logout_revokes_the_whole_chain(): void
    {
        $t1 = $this->login();
        $t2 = $this->refresh($t1['refresh_token'])->assertOk()->json('tokens');
        $this->withToken($t2['access_token'])->postJson('/api/v1/auth/logout')->assertNoContent();
        $this->refresh($t2['refresh_token'])->assertStatus(401);
        $this->assertSame(0, PersonalAccessToken::count());
    }

    public function test_replay_inside_grace_window_returns_identical_tokens(): void
    {
        $t1 = $this->login();
        $t2 = $this->refresh($t1['refresh_token'])->assertOk()->json('tokens');

        $this->travel(10)->seconds();
        $again = $this->refresh($t1['refresh_token'])->assertOk()->json('tokens');

        $this->assertSame($t2, $again);
        $this->assertSame(2, RefreshToken::count()); // tidak ada token baru diterbitkan
        $this->assertSame(0, AuditLog::where('action', 'auth.refresh_reuse')->count());
        $this->assertSame(1, AuditLog::where('action', 'auth.refresh_replay')->count());
        $this->refresh($again['refresh_token'])->assertOk(); // token hasil replay sungguhan berlaku
    }

    public function test_reuse_after_grace_window_revokes_chain_and_is_audited(): void
    {
        $t1 = $this->login();
        $t2 = $this->refresh($t1['refresh_token'])->assertOk()->json('tokens');

        $this->travel(16)->seconds();
        $this->refresh($t1['refresh_token'])->assertStatus(401)->assertJsonPath('error.code', 'refresh_reused');
        $this->refresh($t2['refresh_token'])->assertStatus(401)->assertJsonPath('error.code', 'refresh_invalid');

        $this->assertTrue(AuditLog::where('action', 'auth.refresh_reuse')->exists());
        $this->assertSame(0, RefreshToken::whereNotNull('rotated_payload')->count());
        $this->assertSame(0, PersonalAccessToken::count());
    }

    public function test_grace_payload_is_encrypted_at_rest(): void
    {
        $t1 = $this->login();
        $t2 = $this->refresh($t1['refresh_token'])->assertOk()->json('tokens');
        $payload = RefreshToken::whereNotNull('rotated_payload')->value('rotated_payload');
        $this->assertNotNull($payload);
        $this->assertStringNotContainsString($t2['refresh_token'], $payload);
        $this->assertStringNotContainsString($t2['access_token'], $payload);
    }

    public function test_access_token_is_short_lived(): void
    {
        $ttl = (int) config('nerofy.tokens.access_ttl_minutes');
        $this->assertLessThanOrEqual(30, $ttl);

        $t = $this->login();
        $exp = PersonalAccessToken::first()->expires_at;
        $this->assertTrue($exp->between(now()->addMinutes($ttl - 1), now()->addMinutes($ttl + 1)));

        $this->withToken($t['access_token'])->getJson('/api/v1/me')->assertOk();
        $this->travel($ttl + 1)->minutes();
        $this->freshGuards();
        $this->withToken($t['access_token'])->getJson('/api/v1/me')->assertStatus(401);
    }
}
