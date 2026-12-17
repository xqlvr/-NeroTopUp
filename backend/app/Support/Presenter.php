<?php

namespace App\Support;

use App\Models\Order;
use App\Models\Payment;

/** Bentuk JSON publik. Tidak pernah memuat cost_price, margin, supplier_sku, atau data mentah gateway. */
class Presenter
{
    public static function order(Order $o, bool $withPayment = true): array
    {
        $payment = $withPayment ? ($o->activePayment() ?? $o->payments()->latest('id')->first()) : null;

        return [
            'id' => $o->public_id,
            'status' => $o->status,
            'game' => ['slug' => $o->game_slug, 'name' => $o->game_name],
            'product' => ['sku' => $o->sku, 'name' => $o->product_name],
            'target' => ['user_id' => $o->target_user_id, 'server_id' => $o->target_server_id, 'nickname' => $o->nickname],
            'price' => $o->price,
            'admin_fee' => $o->admin_fee,
            'total' => $o->total,
            'currency' => 'IDR',
            'channel' => $o->channel_code,
            'expires_at' => $o->expires_at?->toIso8601String(),
            'paid_at' => $o->paid_at?->toIso8601String(),
            'completed_at' => $o->completed_at?->toIso8601String(),
            'created_at' => $o->created_at?->toIso8601String(),
            'failure_reason' => $o->failure_reason,
            'sandbox' => ! config('nerofy.live_payments'),
            'payment' => $payment ? self::payment($payment) : null,
        ];
    }

    public static function payment(Payment $p): array
    {
        return [
            'channel' => $p->channel_code,
            'provider' => $p->provider,
            'status' => $p->status,
            'amount' => $p->amount,
            'fee' => $p->fee,
            'va_number' => $p->va_number,
            'bank' => $p->bank,
            'qr_string' => $p->qr_string,
            'deeplink' => $p->deeplink,
            'pay_url' => $p->pay_url,
            'expires_at' => $p->expires_at?->toIso8601String(),
            'paid_at' => $p->paid_at?->toIso8601String(),
        ];
    }
}
