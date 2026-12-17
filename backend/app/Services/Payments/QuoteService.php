<?php

namespace App\Services\Payments;

use App\Models\PaymentChannel;
use App\Models\Product;

/** Harga dan biaya admin SELALU dihitung di server; nilai dari app tidak pernah dipercaya. */
class QuoteService
{
    /** Biaya admin = fee_flat + persen dari harga, dibulatkan ke rupiah terdekat. */
    public function fee(int $price, PaymentChannel $channel): int
    {
        return (int) round($channel->fee_flat + $price * ((float) $channel->fee_percent) / 100);
    }

    /** @return array{price: int, admin_fee: int, total: int} */
    public function quote(Product $product, ?PaymentChannel $channel = null): array
    {
        $fee = $channel ? $this->fee((int) $product->price, $channel) : 0;

        return ['price' => (int) $product->price, 'admin_fee' => $fee, 'total' => (int) $product->price + $fee];
    }
}
