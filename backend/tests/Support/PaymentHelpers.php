<?php

namespace Tests\Support;

use App\Models\Order;
use App\Services\Mock\MockPaymentGateway;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Str;

trait PaymentHelpers
{
    use AuthHelpers;

    protected function seedCatalog(): void
    {
        Artisan::call('catalog:import', ['--file' => base_path('tests/Fixtures/catalog_small.json')]);
    }

    /** @return array{0: array, 1: string} [tokens, order public id] */
    protected function newOrder(string $email = 'gamer@example.com', string $sku = 'mobilelegends:86-diamonds', string $key = 'key-aaaaaaaa', string $uid = '123456789'): array
    {
        $this->freshGuards();
        $t = $this->login($email);
        $id = $this->withToken($t['access_token'])
            ->postJson('/api/v1/orders', ['sku' => $sku, 'target_user_id' => $uid, 'target_server_id' => '1234'], ['Idempotency-Key' => $key])
            ->assertCreated()->json('data.id');

        return [$t, $id];
    }

    protected function payWith(array $tokens, string $orderId, string $channel)
    {
        return $this->withToken($tokens['access_token'])->postJson("/api/v1/orders/$orderId/pay", ['channel' => $channel]);
    }

    /** Mengirim webhook mock bertanda tangan; status gateway diset lebih dulu seperti gateway sungguhan. */
    protected function webhook(string $ref, string $status, int $amount, ?string $event = null, ?string $sig = null, ?string $gatewayStatus = null)
    {
        $body = json_encode(['event_id' => $event ?? Str::uuid()->toString(), 'order_ref' => $ref, 'status' => $status, 'amount' => $amount]);
        $sig ??= hash_hmac('sha256', $body, config('app.key'));
        MockPaymentGateway::setStatus($ref, $gatewayStatus ?? $status);

        return $this->call('POST', '/api/v1/webhooks/mock', [], [], [], ['CONTENT_TYPE' => 'application/json', 'HTTP_X_MOCK_SIGNATURE' => $sig], $body);
    }

    protected function order(string $publicId): Order
    {
        return Order::where('public_id', $publicId)->firstOrFail();
    }
}
