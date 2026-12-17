<?php

namespace App\Services\Orders;

use App\Models\Order;
use App\Models\OrderEvent;
use Illuminate\Support\Facades\DB;

/**
 * Satu-satunya tempat status order berubah. Setiap transisi: kunci baris (lockForUpdate), baca ulang status
 * terbaru (instance basi tidak dipercaya), validasi, simpan, catat di order_events.
 *
 *   pending -> paid | expired | failed        paid -> processing | refunded
 *   processing -> success | failed            failed -> refunded
 *   success, expired, refunded: akhir
 */
class OrderStateMachine
{
    public const TRANSITIONS = [
        'pending' => ['paid', 'expired', 'failed'],
        'paid' => ['processing', 'refunded'],
        'processing' => ['success', 'failed'],
        'failed' => ['refunded'],
        'success' => [],
        'expired' => [],
        'refunded' => [],
    ];

    public static function canTransition(string $from, string $to): bool
    {
        return in_array($to, self::TRANSITIONS[$from] ?? [], true);
    }

    public function transition(Order $order, string $to, string $actor, ?string $reason = null, array $meta = []): Order
    {
        if (! array_key_exists($to, self::TRANSITIONS)) {
            throw new IllegalTransition("Status tidak dikenal: $to");
        }

        return DB::transaction(function () use ($order, $to, $actor, $reason, $meta) {
            $fresh = Order::whereKey($order->id)->lockForUpdate()->firstOrFail();

            if ($fresh->status === $to) { // duplikat (mis. webhook ulang): tidak melakukan apa-apa
                $order->setRawAttributes($fresh->getAttributes(), true);

                return $order;
            }
            if (! self::canTransition($fresh->status, $to)) {
                throw new IllegalTransition("{$fresh->status} -> $to");
            }

            $from = $fresh->status;
            $fresh->status = $to;
            if ($to === 'paid') {
                $fresh->paid_at = now();
            }
            if (in_array($to, ['success', 'failed', 'expired'], true)) {
                $fresh->completed_at = now();
            }
            if ($reason !== null && in_array($to, ['failed', 'expired'], true)) {
                $fresh->failure_reason = $reason;
            }
            $fresh->save();

            OrderEvent::create([
                'order_id' => $fresh->id, 'from_status' => $from, 'to_status' => $to,
                'actor' => $actor, 'reason' => $reason, 'meta' => $meta ?: null,
            ]);

            $order->setRawAttributes($fresh->getAttributes(), true);

            return $order;
        });
    }
}
