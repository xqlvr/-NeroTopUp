<?php

namespace Tests\Feature;

use App\Contracts\PaymentGateway;
use App\Contracts\SupplierService;
use App\Models\OtpCode;
use App\Models\RefreshToken;
use App\Models\User;
use App\Services\Mock\MockPaymentGateway;
use App\Services\Mock\MockSupplierService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use RuntimeException;
use Tests\TestCase;

class ContractsAndCommandsTest extends TestCase
{
    use RefreshDatabase;

    public function test_container_resolves_mock_drivers(): void
    {
        $this->assertInstanceOf(MockPaymentGateway::class, app(PaymentGateway::class));
        $this->assertInstanceOf(MockSupplierService::class, app(SupplierService::class));
    }

    public function test_unknown_driver_fails_loudly(): void
    {
        config(['nerofy.payment_driver' => 'tidak-ada']);
        $this->expectException(RuntimeException::class);
        app(PaymentGateway::class);
    }

    public function test_mock_webhook_signature_is_verified(): void
    {
        $g = new MockPaymentGateway();
        $body = '{"ref":"X"}';
        $sig = hash_hmac('sha256', $body, config('app.key'));
        $this->assertTrue($g->verifyWebhook($body, ['x-mock-signature' => [$sig]]));
        $this->assertFalse($g->verifyWebhook($body, ['x-mock-signature' => ['salah']]));
        $this->assertFalse($g->verifyWebhook($body, []));
    }

    public function test_mock_supplier_contract(): void
    {
        $s = new MockSupplierService();
        $this->assertSame(25_000_000, $s->balance());
        $this->assertSame('MockPlayer-6789', $s->checkNickname('mobilelegends', '12345 6789', '1'));
        $this->assertSame('processing', $s->purchase('R1', 'SKU', '123')['status']);
    }

    public function test_admin_command_creates_staff_and_validates(): void
    {
        $this->artisan('nerofy:admin', ['email' => 'Boss@Example.com', '--name' => 'Boss'])->assertSuccessful();
        $this->assertDatabaseHas('users', ['email' => 'boss@example.com', 'role' => 'admin']);
        $this->assertDatabaseHas('audit_logs', ['action' => 'admin.grant_role']);
        $this->artisan('nerofy:admin', ['email' => 'baru@example.com'])->assertFailed();
        $this->artisan('nerofy:admin', ['email' => 'boss@example.com', '--role' => 'root'])->assertFailed();
        $this->assertSame('admin', User::where('email', 'boss@example.com')->value('role'));
    }

    public function test_prune_removes_only_old_records(): void
    {
        OtpCode::create(['email' => 'a@b.c', 'code_hash' => str_repeat('a', 64), 'expires_at' => now()->subDays(3)]);
        OtpCode::create(['email' => 'd@e.f', 'code_hash' => str_repeat('b', 64), 'expires_at' => now()->addMinutes(3)]);
        $this->artisan('nerofy:prune')->assertSuccessful();
        $this->assertSame(1, OtpCode::count());
        $this->assertSame(0, RefreshToken::count());
    }

    public function test_prune_clears_stale_grace_payloads(): void
    {
        $u = User::create(['email' => 'p@example.com', 'name' => 'P']);
        RefreshToken::create([
            'user_id' => $u->id, 'family_id' => (string) \Illuminate\Support\Str::uuid(), 'token_hash' => str_repeat('c', 64),
            'used_at' => now()->subMinutes(5), 'rotated_payload' => 'x', 'expires_at' => now()->addDay(),
        ]);
        $this->artisan('nerofy:prune')->assertSuccessful();
        $this->assertNull(RefreshToken::first()->rotated_payload);
    }
}
