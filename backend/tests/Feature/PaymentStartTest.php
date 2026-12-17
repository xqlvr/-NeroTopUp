<?php

namespace Tests\Feature;

use App\Models\Order;
use App\Models\Payment;
use App\Models\PaymentChannel;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Mail;
use Tests\Support\PaymentHelpers;
use Tests\TestCase;

class PaymentStartTest extends TestCase
{
    use PaymentHelpers, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        Mail::fake();
        $this->seedCatalog();
    }

    public function test_virtual_account_payment_gets_fee_total_and_expiry_from_the_channel_rules(): void
    {
        [$t, $id] = $this->newOrder();
        $res = $this->payWith($t, $id, 'bca_va')->assertOk()
            ->assertJsonPath('data.channel', 'bca_va')
            ->assertJsonPath('data.admin_fee', 1000)
            ->assertJsonPath('data.total', 23000)
            ->assertJsonPath('data.payment.amount', 23000)
            ->assertJsonPath('data.payment.bank', 'BCA')
            ->assertJsonPath('data.payment.status', 'pending')
            ->assertJsonPath('data.payment.provider', 'mock');
        $this->assertNotEmpty($res->json('data.payment.va_number'));

        $p = Payment::first();
        $this->assertSame("$id-1", $p->gateway_order_id);
        $this->assertTrue($p->expires_at->between(now()->addMinutes(59), now()->addMinutes(61)));
        $this->assertTrue($this->order($id)->expires_at->equalTo($p->expires_at));
    }

    public function test_qris_and_ewallet_return_qr_and_deeplink_with_shorter_wallet_expiry(): void
    {
        [$t, $id] = $this->newOrder();
        $this->assertStringStartsWith('MOCK-QRIS|', $this->payWith($t, $id, 'qris')->assertOk()->json('data.payment.qr_string'));
        $wallet = $this->payWith($t, $id, 'gopay')->assertOk();
        $this->assertNotEmpty($wallet->json('data.payment.deeplink'));
        $this->assertTrue(Payment::where('channel_code', 'gopay')->first()->expires_at->between(now()->addMinutes(14), now()->addMinutes(16)));
    }

    public function test_same_channel_is_idempotent_and_switching_channel_cancels_the_old_payment_and_recalculates_fee(): void
    {
        [$t, $id] = $this->newOrder();
        $this->payWith($t, $id, 'bca_va')->assertOk();
        $this->payWith($t, $id, 'bca_va')->assertOk();
        $this->assertSame(1, Payment::count());

        PaymentChannel::where('code', 'qris')->update(['fee_flat' => 0, 'fee_percent' => 1.5]); // 22000 * 1.5% = 330
        $this->payWith($t, $id, 'qris')->assertOk()->assertJsonPath('data.admin_fee', 330)->assertJsonPath('data.total', 22330);

        $this->assertSame(['cancelled', 'pending'], Payment::orderBy('attempt')->pluck('status')->all());
        $this->assertSame(22330, Payment::where('attempt', 2)->value('amount'));
        $this->assertSame(22330, $this->order($id)->total);
    }

    public function test_unknown_or_inactive_channels_are_rejected(): void
    {
        [$t, $id] = $this->newOrder();
        $this->payWith($t, $id, 'nope')->assertStatus(422)->assertJsonPath('error.code', 'channel_unavailable');
        $this->payWith($t, $id, 'ovo')->assertStatus(422)->assertJsonPath('error.code', 'channel_unavailable');
        $this->assertSame(0, Payment::count());
    }

    public function test_closed_or_expired_orders_cannot_be_paid(): void
    {
        [$t, $id] = $this->newOrder();
        Order::where('public_id', $id)->update(['expires_at' => now()->subMinute()]);
        $this->payWith($t, $id, 'qris')->assertStatus(409)->assertJsonPath('error.code', 'order_expired');

        Order::where('public_id', $id)->update(['expires_at' => now()->addHour(), 'status' => 'success']);
        $this->payWith($t, $id, 'qris')->assertStatus(409)->assertJsonPath('error.code', 'order_not_payable');
    }

    public function test_other_users_cannot_pay_for_my_order(): void
    {
        [, $id] = $this->newOrder('a@example.com');
        $this->freshGuards();
        $b = $this->login('b@example.com');
$this->freshGuards();
        $this->payWith($b, $id, 'qris')->assertStatus(404);
    }

    public function test_mock_gateway_is_refused_in_production(): void
    {
        [$t, $id] = $this->newOrder();
        $this->app['env'] = 'production';
        $this->payWith($t, $id, 'qris')->assertStatus(503)->assertJsonPath('error.code', 'payments_unavailable');
        $this->assertSame(0, Payment::count());
    }
}
