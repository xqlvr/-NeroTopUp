<?php

namespace Tests\Feature;

use App\Models\Order;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Mail;
use Tests\Support\AuthHelpers;
use Tests\TestCase;

class OrderApiTest extends TestCase
{
    use AuthHelpers, RefreshDatabase;

    private const BODY = ['sku' => 'mobilelegends:86-diamonds', 'target_user_id' => '123456789', 'target_server_id' => '1234'];

    protected function setUp(): void
    {
        parent::setUp();
        Mail::fake();
        Artisan::call('catalog:import', ['--file' => base_path('tests/Fixtures/catalog_small.json')]);
    }

    private function loginAs(string $email = 'gamer@example.com'): array
    {
        $this->freshGuards();

        $tokens = $this->login($email);
        $this->freshGuards();

        return $tokens;
    }

    private function placeOrder(array $tokens, array $body = self::BODY, ?string $key = 'key-aaaaaaaa')
    {
        return $this->withToken($tokens['access_token'])->postJson('/api/v1/orders', $body, $key ? ['Idempotency-Key' => $key] : []);
    }

    public function test_price_and_total_come_from_the_server_not_the_client(): void
    {
        $t = $this->loginAs();
        $res = $this->placeOrder($t, self::BODY + ['price' => 1, 'admin_fee' => 0, 'total' => 1])->assertCreated()
            ->assertHeader('Idempotent-Replayed', 'false')
            ->assertJsonPath('data.status', 'pending')
            ->assertJsonPath('data.price', 22000)
            ->assertJsonPath('data.total', 22000)
            ->assertJsonPath('data.payment', null)
            ->assertJsonPath('data.sandbox', true);
        $this->assertStringStartsWith('NRF-', $res->json('data.id'));
        $o = Order::first();
        $this->assertSame('mobilelegends:86-diamonds', $o->sku);
        $this->assertSame('86 Diamonds', $o->product_name);
        $this->assertSame(1, $o->events()->count());
        foreach (['cost_price', 'margin_percent', 'supplier_sku'] as $k) {
            $this->assertStringNotContainsString($k, $res->getContent());
        }
    }

    public function test_same_key_and_body_returns_the_same_order(): void
    {
        $t = $this->loginAs();
        $id = $this->placeOrder($t)->assertCreated()->json('data.id');
        $this->placeOrder($t)->assertOk()->assertHeader('Idempotent-Replayed', 'true')->assertJsonPath('data.id', $id);
        $this->assertSame(1, Order::count());
    }

    public function test_same_key_with_a_different_body_is_rejected(): void
    {
        $t = $this->loginAs();
        $this->placeOrder($t)->assertCreated();
        $this->placeOrder($t, ['sku' => 'mobilelegends:172-diamonds'] + self::BODY)->assertStatus(422)->assertJsonPath('error.code', 'idempotency_conflict');
        $this->assertSame(1, Order::count());
    }

    public function test_idempotency_key_is_per_user(): void
    {
        $a = $this->loginAs('a@example.com');
        $idA = $this->placeOrder($a)->assertCreated()->json('data.id');
        $b = $this->loginAs('b@example.com');
        $this->assertNotSame($idA, $this->placeOrder($b)->assertCreated()->json('data.id'));
    }

    public function test_missing_or_malformed_key_is_rejected(): void
    {
        $t = $this->loginAs();
        $this->placeOrder($t, key: null)->assertStatus(422)->assertJsonPath('error.code', 'idempotency_key_required');
        $this->placeOrder($t, key: 'pendek')->assertStatus(422)->assertJsonPath('error.code', 'idempotency_key_required');
    }

    public function test_target_is_validated_per_game(): void
    {
        $t = $this->loginAs();
        $this->placeOrder($t, ['target_user_id' => 'abc'] + self::BODY)->assertStatus(422)->assertJsonPath('error.code', 'invalid_target');
        $this->placeOrder($t, ['target_server_id' => null] + self::BODY, 'key-bbbbbbbb')->assertStatus(422)->assertJsonPath('error.code', 'invalid_target');
        $this->placeOrder($t, ['target_server_id' => 'a b'] + self::BODY, 'key-cccccccc')->assertStatus(422);
        $this->assertSame(0, Order::count());
    }

    public function test_unknown_or_inactive_products_are_not_orderable(): void
    {
        $t = $this->loginAs();
        $this->placeOrder($t, ['sku' => 'nope:x'] + self::BODY)->assertStatus(404)->assertJsonPath('error.code', 'product_unavailable');
        $this->placeOrder($t, ['sku' => 'tinygame:100-coins', 'target_user_id' => '123456789'], 'key-dddddddd')->assertStatus(404);
    }

    public function test_first_topup_bonus_can_only_be_claimed_once_per_account(): void
    {
        $t = $this->loginAs();
        $bonus = ['sku' => 'mobilelegends:50-50-bonus-diamonds'] + self::BODY;
        $first = $this->placeOrder($t, $bonus)->assertCreated()->json('data.id');
        $this->placeOrder($t, $bonus, 'key-eeeeeeee')->assertCreated(); // belum dibayar: boleh membuat lagi

        Order::where('public_id', $first)->update(['status' => 'paid']);
        $this->placeOrder($t, $bonus, 'key-ffffffff')->assertStatus(422)->assertJsonPath('error.code', 'first_topup_claimed');
        $this->placeOrder($t, ['target_user_id' => '987654321'] + $bonus, 'key-gggggggg')->assertCreated(); // ID lain
    }

    public function test_orders_are_private_to_their_owner(): void
    {
        $a = $this->loginAs('a@example.com');
        $id = $this->placeOrder($a)->assertCreated()->json('data.id');
        $this->withToken($a['access_token'])->getJson("/api/v1/orders/$id")->assertOk()->assertJsonPath('data.id', $id);

        $b = $this->loginAs('b@example.com');
        $this->withToken($b['access_token'])->getJson("/api/v1/orders/$id")->assertStatus(404);
        $this->withToken($b['access_token'])->getJson('/api/v1/orders')->assertJsonCount(0, 'data');

        $this->freshGuards();
        $this->withToken('')->getJson("/api/v1/orders/$id")->assertStatus(401);
    }

    public function test_history_is_newest_first_and_filterable(): void
    {
        $t = $this->loginAs();
        $first = $this->placeOrder($t, key: 'key-hhhhhhhh')->assertCreated()->json('data.id');
        $second = $this->placeOrder($t, ['sku' => 'mobilelegends:172-diamonds'] + self::BODY, 'key-iiiiiiii')->assertCreated()->json('data.id');
        Order::where('public_id', $first)->update(['status' => 'expired']);

        $list = $this->withToken($t['access_token'])->getJson('/api/v1/orders')->assertOk();
        $this->assertSame([$second, $first], array_column($list->json('data'), 'id'));
        $this->withToken($t['access_token'])->getJson('/api/v1/orders?status=pending')->assertJsonCount(1, 'data')->assertJsonPath('data.0.id', $second);
    }

    public function test_channels_show_fee_and_total_for_the_order_and_hide_inactive(): void
    {
        $t = $this->loginAs();
        $id = $this->placeOrder($t)->assertCreated()->json('data.id');
        $rows = collect($this->withToken($t['access_token'])->getJson("/api/v1/orders/$id/channels")->assertOk()->json('data'))->keyBy('code');
        $this->assertSame(1000, $rows['bca_va']['fee']);
        $this->assertSame(23000, $rows['bca_va']['total']);
        $this->assertSame(15, $rows['gopay']['expiry_minutes']);
        $this->assertFalse($rows->has('ovo'));

        $generic = collect($this->withToken($t['access_token'])->getJson('/api/v1/payment-channels')->assertOk()->json('data'))->keyBy('code');
        $this->assertSame(1000, $generic['qris']['fee_flat']);
        $this->assertFalse($generic->has('dana'));
    }
}
