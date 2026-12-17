<?php

namespace Tests\Feature;

use App\Contracts\PaymentGateway;
use App\Events\OrderPaid;
use App\Models\Order;
use App\Models\OrderEvent;
use App\Models\Payment;
use App\Models\PaymentEvent;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Event;
use Illuminate\Support\Facades\Mail;
use Tests\Support\PaymentHelpers;
use Tests\Support\ThrowingGateway;
use Tests\TestCase;

class PaymentWebhookTest extends TestCase
{
    use PaymentHelpers, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        Mail::fake();
config(['queue.default' => 'null']);
        $this->seedCatalog();
    }

    /** @return array{0: string, 1: string, 2: int} [order id, gateway ref, amount] */
    private function payingOrder(string $email = 'gamer@example.com', string $sku = 'mobilelegends:86-diamonds', string $key = 'key-aaaaaaaa', string $uid = '123456789'): array
    {
        [$t, $id] = $this->newOrder($email, $sku, $key, $uid);
        $this->payWith($t, $id, 'bca_va')->assertOk();
        $p = Payment::where('gateway_order_id', 'like', "$id-%")->latest('id')->first();

        return [$id, $p->gateway_order_id, $p->amount];
    }

    public function test_paid_webhook_moves_order_to_paid_and_fires_the_event_once(): void
    {
        [$id, $ref, $amt] = $this->payingOrder();
        Event::fake([OrderPaid::class]);

        $this->webhook($ref, 'paid', $amt)->assertOk()->assertJsonPath('outcome', 'paid');

        $o = $this->order($id);
        $this->assertSame('paid', $o->status);
        $this->assertNotNull($o->paid_at);
        $this->assertSame('paid', Payment::where('gateway_order_id', $ref)->value('status'));
        $this->assertTrue(OrderEvent::where('order_id', $o->id)->where('to_status', 'paid')->where('actor', 'webhook')->exists());
        Event::assertDispatchedTimes(OrderPaid::class, 1);
    }

    public function test_invalid_signature_changes_nothing(): void
    {
        [$id, $ref, $amt] = $this->payingOrder();
        $this->webhook($ref, 'paid', $amt, sig: 'salah')->assertStatus(401);
        $this->assertSame('pending', $this->order($id)->status);
        $this->assertSame(0, PaymentEvent::count());
    }

    public function test_amount_mismatch_is_rejected_and_not_applied(): void
    {
        [$id, $ref, $amt] = $this->payingOrder();
        $this->webhook($ref, 'paid', $amt - 1000)->assertStatus(422)->assertJsonPath('status', 'amount_mismatch');
        $this->assertSame('pending', $this->order($id)->status);
    }

    public function test_unknown_order_and_unknown_provider_are_404(): void
    {
        [, , $amt] = $this->payingOrder();
        $this->webhook('NRF-TIDAKADA-1', 'paid', $amt)->assertStatus(404)->assertJsonPath('status', 'unknown_order');
        $this->postJson('/api/v1/webhooks/midtrans', [])->assertStatus(404)->assertJsonPath('status', 'unknown_provider');
    }

    public function test_duplicate_event_is_acknowledged_but_applied_once(): void
    {
        [$id, $ref, $amt] = $this->payingOrder();
        Event::fake([OrderPaid::class]);

        $this->webhook($ref, 'paid', $amt, event: 'evt-1')->assertOk()->assertJsonPath('status', 'ok');
        $before = OrderEvent::count();
        $this->webhook($ref, 'paid', $amt, event: 'evt-1')->assertOk()->assertJsonPath('status', 'duplicate');

        $this->assertSame($before, OrderEvent::count());
        $this->assertSame(1, PaymentEvent::count());
        Event::assertDispatchedTimes(OrderPaid::class, 1);
    }

    public function test_stale_pending_notification_after_paid_does_not_regress_the_order(): void
    {
        [$id, $ref, $amt] = $this->payingOrder();
        $this->webhook($ref, 'paid', $amt)->assertOk();
        // notifikasi "pending" yang terlambat; status autoritatif di gateway tetap paid
        $this->webhook($ref, 'pending', $amt, gatewayStatus: 'paid')->assertOk()->assertJsonPath('outcome', 'noop');
        $this->assertSame('paid', $this->order($id)->status);
    }

    public function test_expired_webhook_expires_payment_and_order(): void
    {
        [$id, $ref, $amt] = $this->payingOrder();
        $this->webhook($ref, 'expired', $amt)->assertOk()->assertJsonPath('outcome', 'expired');
        $o = $this->order($id);
        $this->assertSame('expired', $o->status);
        $this->assertSame('payment_expired', $o->failure_reason);
        $this->assertSame('expired', Payment::where('gateway_order_id', $ref)->value('status'));
    }

    public function test_payment_after_expiry_is_not_processed_and_is_flagged_for_refund(): void
    {
        [$id, $ref, $amt] = $this->payingOrder();
        $this->webhook($ref, 'expired', $amt)->assertOk();
        $this->webhook($ref, 'paid', $amt)->assertOk()->assertJsonPath('outcome', 'paid_after_close');

        $o = $this->order($id);
        $this->assertSame('expired', $o->status);
        $this->assertTrue($o->needs_refund);
        $this->assertSame('paid', Payment::where('gateway_order_id', $ref)->value('status'));
    }

    public function test_events_for_a_cancelled_payment_are_ignored(): void
    {
        [$id, $ref1, $amt1] = $this->payingOrder();
        [$t] = [$this->login('gamer@example.com')];
        $this->payWith($t, $id, 'qris')->assertOk(); // bca_va dibatalkan
        $this->webhook($ref1, 'expired', $amt1)->assertOk()->assertJsonPath('outcome', 'ignored_cancelled');
        $this->assertSame('pending', $this->order($id)->status);
    }

    public function test_bonus_claim_race_second_payer_fails_and_is_flagged_for_refund(): void
    {
        $bonus = 'mobilelegends:50-50-bonus-diamonds';
        [$a, $refA, $amtA] = $this->payingOrder('a@example.com', $bonus, 'key-aaaaaaaa');
        [$b, $refB, $amtB] = $this->payingOrder('b@example.com', $bonus, 'key-bbbbbbbb'); // ID sama, keduanya masih pending

        $this->webhook($refA, 'paid', $amtA)->assertOk()->assertJsonPath('outcome', 'paid');
        $this->webhook($refB, 'paid', $amtB)->assertOk()->assertJsonPath('outcome', 'claim_conflict');

        $this->assertSame('paid', $this->order($a)->status);
        $ob = $this->order($b);
        $this->assertSame('failed', $ob->status);
        $this->assertSame('first_topup_claimed', $ob->failure_reason);
        $this->assertTrue($ob->needs_refund);
    }

    public function test_gateway_failure_returns_503_and_a_retry_of_the_same_event_is_processed(): void
    {
        [$id, $ref, $amt] = $this->payingOrder();
        $this->app->bind(PaymentGateway::class, fn () => new ThrowingGateway());
        $this->webhook($ref, 'paid', $amt, event: 'evt-retry')->assertStatus(503);
        $this->assertSame(0, PaymentEvent::count()); // baris anti-duplikat ikut di-rollback
        $this->assertSame('pending', $this->order($id)->status);

        $this->app->forgetInstance(PaymentGateway::class);
        $this->app->bind(PaymentGateway::class, fn () => new \App\Services\Mock\MockPaymentGateway());
        $this->webhook($ref, 'paid', $amt, event: 'evt-retry')->assertOk()->assertJsonPath('outcome', 'paid');
        $this->assertSame('paid', $this->order($id)->status);
    }

    public function test_mock_webhook_is_unavailable_in_production(): void
    {
        [, $ref, $amt] = $this->payingOrder();
        $this->app['env'] = 'production';
        $this->webhook($ref, 'paid', $amt)->assertStatus(404);
    }

    public function test_simulate_command_goes_through_the_webhook_path_and_supports_duplicates(): void
    {
        [$id] = $this->payingOrder();
        $this->artisan('payments:simulate', ['order' => $id, 'status' => 'paid', '--event' => 'sim-1'])->assertSuccessful();
        $this->assertSame('paid', $this->order($id)->status);
        $this->artisan('payments:simulate', ['order' => $id, 'status' => 'paid', '--event' => 'sim-1'])->assertSuccessful();
        $this->assertSame(1, PaymentEvent::where('event_key', 'sim-1')->count());
        $this->artisan('payments:simulate', ['order' => 'NRF-BELUMADA', 'status' => 'paid'])->assertFailed();
        $this->artisan('payments:simulate', ['order' => $id, 'status' => 'aneh'])->assertFailed();
    }
}
