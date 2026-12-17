<?php

namespace App\Services\Orders;

use App\Exceptions\ApiError;
use App\Models\Order;
use App\Models\OrderEvent;
use App\Models\Product;
use App\Models\User;
use App\Services\Payments\QuoteService;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Support\Str;

class OrderService
{
    public function __construct(private QuoteService $quote)
    {
    }

    /**
     * Membuat order PENDING. Harga dan biaya dihitung di sini dari database; input harga dari klien diabaikan.
     * Idempotensi: kunci sama + isi sama = order yang sama; kunci sama + isi beda = 422.
     *
     * @param  array{sku: string, target_user_id: string, target_server_id?: ?string}  $data
     * @return array{0: Order, 1: bool} [order, replayed]
     */
    public function create(User $user, string $key, array $data): array
    {
        $product = Product::with('game')->where('sku', $data['sku'])->where('is_active', true)->first();
        if (! $product || ! $product->game->is_active) {
            throw new ApiError('product_unavailable', 'Produk tidak tersedia.', 404);
        }
        $game = $product->game;

        $uid = trim((string) $data['target_user_id']);
        if (! preg_match('~'.str_replace('~', '\~', $game->id_regex).'~u', $uid)) {
            throw new ApiError('invalid_target', 'Format '.$game->id_label.' tidak valid.');
        }
        $sid = null;
        if ($game->needs_server) {
            $sid = trim((string) ($data['target_server_id'] ?? ''));
            if (! preg_match('/^[A-Za-z0-9]{1,10}$/', $sid)) {
                throw new ApiError('invalid_target', 'Server / Zone ID wajib diisi dengan benar.');
            }
        }

        $hash = hash('sha256', json_encode([$product->sku, $uid, $sid]));
        $existing = Order::where('user_id', $user->id)->where('idempotency_key', $key)->first();
        if ($existing) {
            return [$this->replay($existing, $hash), true];
        }

        $claimKey = null;
        if ($product->is_first_topup) {
            $claimKey = "{$game->id}:{$uid}:".($sid ?? '').":{$product->id}";
            $taken = Order::where('claim_key', $claimKey)->whereIn('status', ['paid', 'processing', 'success'])->exists();
            if ($taken) {
                throw new ApiError('first_topup_claimed', 'Bonus top up pertama untuk ID ini sudah diklaim.');
            }
        }

        $q = $this->quote->quote($product);
        try {
            $order = Order::create([
                'public_id' => 'NRF-'.Str::upper((string) Str::ulid()),
                'user_id' => $user->id, 'game_id' => $game->id, 'product_id' => $product->id,
                'game_slug' => $game->slug, 'game_name' => $game->name, 'sku' => $product->sku, 'product_name' => $product->name,
                'target_user_id' => $uid, 'target_server_id' => $sid,
                'price' => $q['price'], 'admin_fee' => $q['admin_fee'], 'total' => $q['total'],
                'status' => 'pending', 'idempotency_key' => $key, 'request_hash' => $hash, 'claim_key' => $claimKey,
                'expires_at' => now()->addMinutes((int) config('nerofy.orders.pending_ttl_minutes')),
            ]);
        } catch (UniqueConstraintViolationException) { // permintaan paralel dengan kunci yang sama
            return [$this->replay(Order::where('user_id', $user->id)->where('idempotency_key', $key)->firstOrFail(), $hash), true];
        }
        OrderEvent::create(['order_id' => $order->id, 'from_status' => null, 'to_status' => 'pending', 'actor' => 'user', 'reason' => 'created']);

        return [$order, false];
    }

    private function replay(Order $existing, string $hash): Order
    {
        if (! hash_equals($existing->request_hash, $hash)) {
            throw new ApiError('idempotency_conflict', 'Idempotency-Key ini sudah dipakai untuk permintaan yang berbeda.');
        }

        return $existing;
    }
}
