<?php

namespace Tests\Feature;

use App\Models\PaymentChannel;
use Illuminate\Database\QueryException;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Schema;
use App\Services\Payments\QuoteService;
use Tests\Support\MakesOrders;
use Tests\TestCase;

class QuoteAndSchemaTest extends TestCase
{
    use MakesOrders, RefreshDatabase;

    public function test_tables_exist(): void
    {
        foreach (['orders', 'order_events', 'payment_channels', 'payments', 'payment_events'] as $t) {
            $this->assertTrue(Schema::hasTable($t), $t);
        }
    }

    public function test_channels_are_seeded_with_flat_fee_and_expiry(): void
    {
        $this->assertGreaterThanOrEqual(10, PaymentChannel::count());
        $this->assertSame(0, PaymentChannel::where('fee_flat', '!=', 1000)->count());
        $this->assertSame(60, PaymentChannel::where('code', 'bca_va')->value('expiry_minutes'));
        $this->assertSame(60, PaymentChannel::where('code', 'qris')->value('expiry_minutes'));
        $this->assertSame(15, PaymentChannel::where('code', 'gopay')->value('expiry_minutes'));
        $this->assertFalse((bool) PaymentChannel::where('code', 'ovo')->value('is_active'));
        $this->assertTrue((bool) PaymentChannel::where('code', 'qris')->value('is_active'));
    }

    public function test_fee_is_flat_plus_percent_rounded(): void
    {
        $q = new QuoteService();
        $p = $this->makeProduct(['price' => 22000]);
        $flat = PaymentChannel::where('code', 'bca_va')->first();
        $this->assertSame(['price' => 22000, 'admin_fee' => 1000, 'total' => 23000], $q->quote($p, $flat));
        $this->assertSame(['price' => 22000, 'admin_fee' => 0, 'total' => 22000], $q->quote($p));

        $flat->fee_percent = 0.7; // 22000 * 0.7% = 154
        $this->assertSame(1154, $q->fee(22000, $flat));
        $flat->fee_flat = 0;
        $flat->fee_percent = 1.5; // 333 * 1.5% = 4.995 -> 5
        $this->assertSame(5, $q->fee(333, $flat));
    }

    public function test_only_one_paid_order_per_bonus_claim(): void
    {
        $key = 'g:123456789:1234:p1';
        $this->makeOrder(['claim_key' => $key, 'status' => 'pending']);
        $this->makeOrder(['claim_key' => $key, 'status' => 'pending']); // pending boleh banyak
        $this->makeOrder(['claim_key' => $key, 'status' => 'paid']);
        $this->expectException(QueryException::class);
        $this->makeOrder(['claim_key' => $key, 'status' => 'success']);
    }

    public function test_idempotency_key_is_unique_per_user(): void
    {
        $u = $this->makeUser();
        $this->makeOrder(['user' => $u, 'idempotency_key' => 'abcdefgh1']);
        $this->makeOrder(['user' => $this->makeUser('lain@example.com'), 'idempotency_key' => 'abcdefgh1']);
        $this->expectException(QueryException::class);
        $this->makeOrder(['user' => $u, 'idempotency_key' => 'abcdefgh1']);
    }
}
