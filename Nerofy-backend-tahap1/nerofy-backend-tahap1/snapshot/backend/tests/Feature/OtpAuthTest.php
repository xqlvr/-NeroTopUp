<?php

namespace Tests\Feature;

use App\Models\OtpCode;
use App\Mail\OtpMail;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Mail;
use Tests\Support\AuthHelpers;
use Tests\TestCase;

class OtpAuthTest extends TestCase
{
    use AuthHelpers, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        Mail::fake();
    }

    private function verify(array $body)
    {
        return $this->postJson('/api/v1/auth/otp/verify', $body);
    }

    public function test_first_login_requires_name_then_creates_user(): void
    {
        $email = 'new@example.com';
        $code = $this->otpCode($email);

        $this->verify(['email' => $email, 'code' => $code])->assertStatus(422)->assertJsonPath('error.code', 'name_required');
        $this->assertDatabaseMissing('users', ['email' => $email]);

        $this->verify(['email' => $email, 'code' => $code, 'name' => 'Budi'])->assertOk()
            ->assertJsonPath('user.name', 'Budi')->assertJsonPath('user.role', 'customer')
            ->assertJsonStructure(['tokens' => ['access_token', 'refresh_token', 'access_expires_at', 'refresh_expires_at']]);
        $this->assertDatabaseHas('users', ['email' => $email, 'role' => 'customer']);
    }

    public function test_returning_user_does_not_need_name(): void
    {
        $this->login('back@example.com', 'Siti');
        $code = $this->otpCode('back@example.com');
        $this->verify(['email' => 'back@example.com', 'code' => $code])->assertOk()->assertJsonPath('user.name', 'Siti');
    }

    public function test_code_cannot_be_reused(): void
    {
        $code = $this->otpCode('once@example.com');
        $this->verify(['email' => 'once@example.com', 'code' => $code, 'name' => 'Ani'])->assertOk();
        $this->verify(['email' => 'once@example.com', 'code' => $code, 'name' => 'Ani'])->assertStatus(422)->assertJsonPath('error.code', 'otp_invalid');
    }

    public function test_wrong_code_locks_after_max_attempts(): void
    {
        $code = $this->otpCode('lock@example.com');
        $wrong = $code === '000000' ? '111111' : '000000';
        for ($i = 0; $i < 5; $i++) {
            $this->verify(['email' => 'lock@example.com', 'code' => $wrong, 'name' => 'X1'])->assertStatus(422)->assertJsonPath('error.code', 'otp_invalid');
        }
        $this->verify(['email' => 'lock@example.com', 'code' => $code, 'name' => 'X1'])->assertStatus(429)->assertJsonPath('error.code', 'otp_locked');
    }

    public function test_expired_code_is_rejected(): void
    {
        $code = $this->otpCode('old@example.com');
        $this->travel(6)->minutes();
        $this->verify(['email' => 'old@example.com', 'code' => $code, 'name' => 'Old'])->assertStatus(422)->assertJsonPath('error.code', 'otp_expired');
    }

    public function test_new_code_invalidates_previous_one(): void
    {
        $first = $this->otpCode('two@example.com');
        $second = $this->otpCode('two@example.com');
        $this->assertNotSame($first, $second);
        $this->verify(['email' => 'two@example.com', 'code' => $first, 'name' => 'Two'])->assertStatus(422);
        $this->verify(['email' => 'two@example.com', 'code' => $second, 'name' => 'Two'])->assertOk();
    }

    public function test_code_is_stored_hashed(): void
    {
        $code = $this->otpCode('hash@example.com');
        $row = OtpCode::first();
        $this->assertNotSame($code, $row->code_hash);
        $this->assertSame(64, strlen($row->code_hash));
    }

    public function test_request_is_rate_limited_per_email(): void
    {
        for ($i = 0; $i < 3; $i++) {
            $this->postJson('/api/v1/auth/otp/request', ['email' => 'spam@example.com'])->assertStatus(202);
        }
        $this->postJson('/api/v1/auth/otp/request', ['email' => 'spam@example.com'])
            ->assertStatus(429)->assertJsonPath('error.code', 'rate_limited')->assertHeader('Retry-After');
        // email lain dari IP yang sama masih boleh
        $this->postJson('/api/v1/auth/otp/request', ['email' => 'other@example.com'])->assertStatus(202);
    }

    public function test_request_is_rate_limited_per_ip(): void
    {
        config(['nerofy.otp.request_per_ip.max' => 2]);
        $this->postJson('/api/v1/auth/otp/request', ['email' => 'a1@example.com'])->assertStatus(202);
        $this->postJson('/api/v1/auth/otp/request', ['email' => 'a2@example.com'])->assertStatus(202);
        $this->postJson('/api/v1/auth/otp/request', ['email' => 'a3@example.com'])->assertStatus(429)->assertJsonPath('error.code', 'rate_limited');
    }

    public function test_request_validates_email(): void
    {
        $this->postJson('/api/v1/auth/otp/request', ['email' => 'bukan-email'])->assertStatus(422)->assertJsonPath('error.code', 'validation_error');
    }

    public function test_email_is_normalised(): void
    {
        $this->postJson('/api/v1/auth/otp/request', ['email' => '  MiXed@Example.COM '])->assertStatus(202);
        $this->assertDatabaseHas('otp_codes', ['email' => 'mixed@example.com']);
    }

    public function test_subject_does_not_contain_the_code(): void
    {
        $code = $this->otpCode('subj@example.com');
        Mail::assertSent(OtpMail::class, fn (OtpMail $m) => ! str_contains($m->envelope()->subject, $code));
    }

    public function test_production_refuses_log_or_array_mailer_and_sends_nothing(): void
    {
        $this->app['env'] = 'production'; // mail.default = array di phpunit.xml
        $this->postJson('/api/v1/auth/otp/request', ['email' => 'prod@example.com'])
            ->assertStatus(503)->assertJsonPath('error.code', 'mail_not_configured');
        Mail::assertNothingSent();
        $this->assertSame(0, OtpCode::count());
    }

    public function test_production_refuses_failover_that_contains_log(): void
    {
        $this->app['env'] = 'production';
        config(['mail.default' => 'failover', 'mail.mailers.failover' => ['transport' => 'failover', 'mailers' => ['smtp', 'log']]]);
        $this->postJson('/api/v1/auth/otp/request', ['email' => 'prod@example.com'])->assertStatus(503);
        Mail::assertNothingSent();
    }

    public function test_production_with_real_mailer_never_writes_the_code_to_logs(): void
    {
        $path = tempnam(sys_get_temp_dir(), 'otplog');
        config([
            'mail.default' => 'smtp', 'logging.default' => 'single',
            'logging.channels.single.path' => $path, 'logging.channels.single.level' => 'debug',
        ]);
        $this->app['env'] = 'production';

        $code = $this->otpCode('prodok@example.com');
        $this->verify(['email' => 'prodok@example.com', 'code' => $code, 'name' => 'Prod'])->assertOk();
        $this->verify(['email' => 'prodok@example.com', 'code' => '000000'])->assertStatus(422);

        $this->assertStringNotContainsString($code, (string) file_get_contents($path));
    }
}
