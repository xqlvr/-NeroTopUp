<?php

namespace Tests\Feature;

use App\Contracts\PaymentGateway;
use App\Models\Order;
use App\Models\Payment;
use App\Services\Mock\MockPaymentGateway;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Mail;
use Tests\Support\PaymentHelpers;
use Tests\Support\ThrowingGateway;
use Tests\TestCase;

class ExpireReconcileTest extends TestCase
{
    use PaymentHelpers, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        Mail::fake();
        $this->seedCatalog();
    }

    private function past(string $id): void
    {
        Order::where('public_id', $id)->update(['expires_at' => now()->subMinute()]);
    }

    public function test_unpaid_order_without_payment_expires(): void
    {
        [, $id] = $this->newOrder();
        $this->past($id);
        $this->artisan('orders:expire')->assertSuccessful();
        $o = $this->order($id);
        $this->assertSame('expired', $o->status);
        $this->assertSame('expired_unpaid', $o->failure_reason);
    }

    public function test_pending_payment_is_cancelled_at_gateway_and_order_expires(): void
    {
        [$t, $id] = $this->newOrder();
        $this->payWith($t, $id, 'qris')->assertOk();
        $this->past($id);
        $this->artisan('orders:expire')->assertSuccessful();

        $this->assertSame('expired', $this->order($id)->status);
        $this->assertSame('expired', Payment::first()->status);
        $this->assertSame('cancelled', (new MockPaymentGateway())->getStatus("$id-1")['status']);
    }

    public function test_order_paid_at_gateway_with_lost_webhook_is_not_expired_but_processed(): void
    {
        [$t, $id] = $this->newOrder();
        $this->payWith($t, $id, 'qris')->assertOk();
        MockPaymentGateway::setStatus("$id-1", 'paid'); // sudah dibayar di gateway, webhook tidak pernah sampai
        $this->past($id);

        $this->artisan('orders:expire')->assertSuccessful();

        $this->assertSame('success', $this->order($id)->status); // paid -> processing -> success (antrean sync)
        $this->assertSame('paid', Payment::first()->status);
    }

    public function test_orders_still_within_their_window_are_untouched(): void
    {
        [$t, $id] = $this->newOrder();
        $this->payWith($t, $id, 'qris')->assertOk();
        $this->artisan('orders:expire')->assertSuccessful();
        $this->assertSame('pending', $this->order($id)->status);
    }

    public function test_reconcile_picks_up_old_pending_payments_only(): void
    {
        [$t, $old] = $this->newOrder('a@example.com', key: 'key-aaaaaaaa');
        $this->payWith($t, $old, 'qris')->assertOk();
        [$t2, $young] = $this->newOrder('b@example.com', key: 'key-bbbbbbbb');
        $this->payWith($t2, $young, 'qris')->assertOk();
        MockPaymentGateway::setStatus("$old-1", 'paid');
        MockPaymentGateway::setStatus("$young-1", 'paid');
        Payment::where('gateway_order_id', "$old-1")->update(['created_at' => now()->subMinutes(5)]);

        $this->artisan('payments:reconcile')->assertSuccessful();

        $this->assertSame('success', $this->order($old)->status);
        $this->assertSame('pending', $this->order($young)->status); // terlalu baru: tunggu webhook
    }

    public function test_unreachable_gateway_leaves_state_untouched(): void
    {
        [$t, $id] = $this->newOrder();
        $this->payWith($t, $id, 'qris')->assertOk();
        Payment::query()->update(['created_at' => now()->subMinutes(10)]);
        $this->past($id);
        $this->app->bind(PaymentGateway::class, fn () => new ThrowingGateway());

        $this->artisan('payments:reconcile')->assertSuccessful();
        $this->artisan('orders:expire')->assertSuccessful();

        $this->assertSame('pending', $this->order($id)->status);
        $this->assertSame('pending', Payment::first()->status);
    }
}
