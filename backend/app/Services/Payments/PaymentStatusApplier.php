<?php

namespace App\Services\Payments;

use App\Events\OrderPaid;
use App\Models\Order;
use App\Models\OrderEvent;
use App\Models\Payment;
use App\Services\Orders\OrderStateMachine;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Support\Facades\DB;

/**
 * Satu-satunya jalur yang mengubah status pembayaran + order akibat kabar dari gateway (webhook, rekonsiliasi,
 * kedaluwarsa). Monoton: kabar yang datang terlambat/terbalik tidak memundurkan status.
 */
class PaymentStatusApplier
{
    public function __construct(private OrderStateMachine $sm)
    {
    }

    /** @return string hasil: paid|paid_after_close|claim_conflict|expired|failed|cancelled|noop|ignored_* */
    public function apply(Payment $payment, string $status, string $actor, array $meta = []): string
    {
        return DB::transaction(function () use ($payment, $status, $actor, $meta) {
            $p = Payment::whereKey($payment->id)->lockForUpdate()->firstOrFail();
            $order = Order::whereKey($p->order_id)->lockForUpdate()->firstOrFail();

            if ($status === 'paid') {
                if ($p->status === 'paid') {
                    return 'noop';
                }
                $p->update(['status' => 'paid', 'paid_at' => now()]);

                if ($order->status === 'pending') {
                    try {
                        $this->sm->transition($order, 'paid', $actor, null, $meta);
                    } catch (UniqueConstraintViolationException) {
                        // Bonus top up pertama sudah dibayar lewat order lain: uang masuk, barang tidak boleh diproses.
                        $order->refresh();
                        $order->needs_refund = true;
                        $order->save();
                        $this->sm->transition($order, 'failed', $actor, 'first_topup_claimed', $meta);

                        return 'claim_conflict';
                    }

                    return 'paid';
                }

                // Uang masuk setelah order ditutup (kedaluwarsa/gagal): jangan diproses, tandai untuk refund.
                $order->needs_refund = true;
                $order->save();
                OrderEvent::create([
                    'order_id' => $order->id, 'from_status' => $order->status, 'to_status' => $order->status,
                    'actor' => $actor, 'reason' => 'payment_after_close', 'meta' => $meta ?: null,
                ]);

                return 'paid_after_close';
            }

            if ($p->status === 'paid') {
                return 'ignored_after_paid';
            }
            if ($p->status === 'cancelled') {
                return 'ignored_cancelled';
            }
            if ($p->status !== 'pending') {
                return 'ignored_terminal';
            }

            switch ($status) {
                case 'expired':
                    $p->update(['status' => 'expired']);
                    if ($order->status === 'pending') {
                        $this->sm->transition($order, 'expired', $actor, 'payment_expired', $meta);
                    }

                    return 'expired';
                case 'failed':
                    $p->update(['status' => 'failed']);
                    if ($order->status === 'pending') {
                        $this->sm->transition($order, 'failed', $actor, 'payment_failed', $meta);
                    }

                    return 'failed';
                case 'cancelled':
                    $p->update(['status' => 'cancelled']);

                    return 'cancelled';
                default:
                    return 'noop';
            }
        });
    }

    /** Dipanggil SETELAH apply() selesai (di luar transaksi). */
    public function notify(string $outcome, Payment $payment): void
    {
        if ($outcome === 'paid') {
            event(new OrderPaid($payment->order_id));
        }
    }
}
