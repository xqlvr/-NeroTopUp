<?php

namespace Tests\Feature;

use App\Models\Order;
use App\Services\Orders\IllegalTransition;
use App\Services\Orders\OrderStateMachine;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\Support\MakesOrders;
use Tests\TestCase;

class OrderStateMachineTest extends TestCase
{
    use MakesOrders, RefreshDatabase;

    private function sm(): OrderStateMachine
    {
        return new OrderStateMachine();
    }

    public function test_happy_path_records_events_and_timestamps(): void
    {
        $o = $this->makeOrder();
        $this->sm()->transition($o, 'paid', 'webhook');
        $this->assertNotNull($o->paid_at);
        $this->sm()->transition($o, 'processing', 'system');
        $this->sm()->transition($o, 'success', 'system');

        $this->assertSame('success', $o->fresh()->status);
        $this->assertNotNull($o->fresh()->completed_at);
        $this->assertSame(['pending>paid', 'paid>processing', 'processing>success'], $o->events()->orderBy('id')->get()->map(fn ($e) => "{$e->from_status}>{$e->to_status}")->all());
    }

    public function test_every_illegal_transition_is_rejected(): void
    {
        foreach (Order::STATUSES as $from) {
            foreach (Order::STATUSES as $to) {
                if ($from === $to || OrderStateMachine::canTransition($from, $to)) {
                    continue;
                }
                $o = $this->makeOrder(['status' => $from]);
                try {
                    $this->sm()->transition($o, $to, 'system');
                    $this->fail("$from -> $to seharusnya ditolak");
                } catch (IllegalTransition) {
                    $this->assertSame($from, $o->fresh()->status);
                }
            }
        }
    }

    public function test_terminal_states_have_no_exit_except_failed_to_refunded(): void
    {
        foreach (['success', 'expired', 'refunded'] as $s) {
            $this->assertSame([], OrderStateMachine::TRANSITIONS[$s]);
        }
        $this->assertSame(['refunded'], OrderStateMachine::TRANSITIONS['failed']);
    }

    public function test_repeating_the_same_transition_is_a_silent_noop(): void
    {
        $o = $this->makeOrder();
        $this->sm()->transition($o, 'paid', 'webhook');
        $this->sm()->transition($o, 'paid', 'webhook');
        $this->assertSame(1, $o->events()->count());
    }

    public function test_stale_instance_cannot_override_a_newer_status(): void
    {
        $a = $this->makeOrder();
        $stale = Order::find($a->id);
        $this->sm()->transition($a, 'paid', 'webhook');
        $this->expectException(IllegalTransition::class);
        $this->sm()->transition($stale, 'expired', 'scheduler'); // $stale masih mengira pending
    }

    public function test_reason_is_kept_for_failed_and_survives_refund(): void
    {
        $o = $this->makeOrder(['status' => 'processing']);
        $this->sm()->transition($o, 'failed', 'system', 'supplier_failed');
        $this->sm()->transition($o, 'refunded', 'admin');
        $this->assertSame('supplier_failed', $o->fresh()->failure_reason);
    }

    public function test_unknown_target_status_is_rejected(): void
    {
        $this->expectException(IllegalTransition::class);
        $this->sm()->transition($this->makeOrder(), 'bogus', 'system');
    }
}
