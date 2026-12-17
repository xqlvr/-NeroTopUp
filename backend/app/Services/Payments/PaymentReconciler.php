<?php

namespace App\Services\Payments;

use App\Contracts\PaymentGateway;
use App\Models\Payment;
use Illuminate\Support\Facades\Log;
use Throwable;

/** Menyamakan pembayaran lokal dengan status autoritatif gateway (jaring pengaman bila webhook hilang). */
class PaymentReconciler
{
    public function __construct(private PaymentGateway $gateway, private PaymentStatusApplier $applier)
    {
    }

    /** @param  bool  $expireIfPending  true bila masa berlaku habis: pembayaran yang masih pending dibatalkan di gateway lalu dianggap kedaluwarsa */
    public function reconcile(Payment $payment, bool $expireIfPending = false): string
    {
        try {
            $status = $this->gateway->getStatus($payment->gateway_order_id)['status'];
        } catch (Throwable $e) {
            Log::warning('payment.reconcile_unreachable', ['provider' => $payment->provider, 'exception' => get_class($e)]);

            return 'gateway_unreachable';
        }
        if ($status === 'pending' && $expireIfPending) {
            try {
                $this->gateway->cancel($payment->gateway_order_id);
            } catch (Throwable) {
                // dibiarkan: gateway akan mengakhiri sendiri
            }
            $status = 'expired';
        }

        $outcome = $this->applier->apply($payment, $status, 'scheduler', ['via' => 'reconcile']);
        $this->applier->notify($outcome, $payment);

        return $outcome;
    }
}
