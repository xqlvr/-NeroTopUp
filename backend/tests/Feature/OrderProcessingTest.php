<?php

namespace Tests\Feature;

use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Mail;
use App\Models\Payment;
use App\Services\Orders\OrderProcessor;
use Tests\Support\PaymentHelpers;
use Tests\TestCase;

class OrderProcessingTest extends TestCase
{
    use PaymentHelpers, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        Mail::fake();
        $this->seedCatalog();
    }

    /** @return string public id; membayar order lewat webhook mock */
    private function paidOrder(string $uid): string
    {
        [$t, $id] = $this->newOrder(uid: $uid);
        $this->payWith($t, $id, 'qris')->assertOk();
        $p = Payment::where('gateway_order_id', "$id-1")->firstOrFail();
        $this->webhook($p->gateway_order_id, 'paid', $p->amount)->assertOk();

        return $id;
    }

    public function test_paid_order_is_processed_to_success(): void
    {
        $id = $this->paidOrder('123456789');
        $o = $this->order($id);
        $this->assertSame('success', $o->status);
        $this->assertNotNull($o->supplier_ref);
        $this->assertNotNull($o->completed_at);
        $this->assertFalse($o->needs_refund);
        $path = $o->events()->orderBy('id')->get()
            ->filter(fn ($e) => $e->from_status !== null && $e->from_status !== $e->to_status)
            ->map(fn ($e) => "{$e->from_status}>{$e->to_status}")->values()->all();
        $this->assertSame(['pending>paid', 'paid>processing', 'processing>success'], $path);
    }

    public function test_supplier_failure_marks_the_order_failed_and_needing_refund(): void
    {
        $id = $this->paidOrder('123450000');
        $o = $this->order($id);
        $this->assertSame('failed', $o->status);
        $this->assertSame('supplier_failed', $o->failure_reason);
        $this->assertTrue($o->needs_refund);
    }

    public function test_stuck_supplier_stops_polling_and_stays_processing(): void
    {
        config(['nerofy.supplier_poll.max_attempts' => 3]);
        $id = $this->paidOrder('123459999');
        $o = $this->order($id);
        $this->assertSame('processing', $o->status);
        $this->assertFalse($o->needs_refund);
        $this->assertSame(3, $o->process_attempts);
    }

    public function test_processing_is_idempotent_after_completion(): void
    {
        $id = $this->paidOrder('123456789');
        $before = $this->order($id)->events()->count();
        $processor = app(OrderProcessor::class);
        $this->assertSame('done', $processor->run($this->order($id)->id));
        $this->assertSame('done', $processor->run($this->order($id)->id));
        $this->assertSame($before, $this->order($id)->events()->count());
        $this->assertSame('success', $this->order($id)->status);
    }

    public function test_unpaid_orders_are_never_processed(): void
    {
        [$t, $id] = $this->newOrder();
        $this->assertSame('done', app(OrderProcessor::class)->run($this->order($id)->id));
        $this->assertSame('pending', $this->order($id)->status);
        $this->assertNull($this->order($id)->supplier_ref);
    }
}
