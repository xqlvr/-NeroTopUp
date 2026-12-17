<?php

namespace App\Services\Payments;

use App\Contracts\PaymentGateway;
use App\Exceptions\ApiError;
use App\Models\Order;
use App\Models\OrderEvent;
use App\Models\Payment;
use App\Models\PaymentChannel;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Throwable;

class PaymentService
{
    public function __construct(private PaymentGateway $gateway, private QuoteService $quote)
    {
    }

    /**
     * Memulai (atau melanjutkan) pembayaran untuk order PENDING lewat [channel]. Biaya admin dihitung ulang dari
     * aturan channel di database. Channel yang sama = pembayaran yang sama; channel lain = pembayaran lama dibatalkan.
     */
    public function start(Order $order, PaymentChannel $channel): Payment
    {
        if (app()->isProduction() && ($this->gateway->name() === 'mock' || ! config('nerofy.live_payments'))) {
            throw new ApiError('payments_unavailable', 'Pembayaran belum tersedia.', 503);
        }
        if (! $channel->is_active) {
            throw new ApiError('channel_unavailable', 'Metode pembayaran tidak tersedia.');
        }

        return DB::transaction(function () use ($order, $channel) {
            $o = Order::with('user')->whereKey($order->id)->lockForUpdate()->firstOrFail();
            if ($o->status !== 'pending') {
                throw new ApiError('order_not_payable', "Pesanan tidak dapat dibayar (status {$o->status}).", 409);
            }
            if ($o->expires_at && $o->expires_at->isPast()) {
                throw new ApiError('order_expired', 'Pesanan sudah kedaluwarsa. Buat pesanan baru.', 409);
            }

            $active = Payment::where('order_id', $o->id)->where('status', 'pending')->latest('id')->first();
            if ($active && $active->channel_code === $channel->code && (! $active->expires_at || $active->expires_at->isFuture())) {
                return $active;
            }
            if ($active) {
                $this->cancel($active);
            }

            $fee = $this->quote->fee($o->price, $channel);
            $total = $o->price + $fee;
            $attempt = (int) Payment::where('order_id', $o->id)->max('attempt') + 1;
            $gatewayOrderId = $o->public_id.'-'.$attempt;
            $expires = now()->addMinutes($channel->expiry_minutes);

            try {
                $charge = $this->gateway->createCharge($gatewayOrderId, $total, $channel->code, [
                    'name' => $o->user?->name, 'email' => $o->user?->email,
                ], $expires);
            } catch (Throwable $e) {
                Log::error('payment.charge_failed', ['provider' => $this->gateway->name(), 'exception' => get_class($e)]);
                throw new ApiError('gateway_error', 'Gateway pembayaran sedang bermasalah. Coba lagi.', 502);
            }

            $payment = Payment::create([
                'order_id' => $o->id, 'attempt' => $attempt, 'provider' => $this->gateway->name(),
                'channel_code' => $channel->code, 'gateway_order_id' => $gatewayOrderId, 'provider_ref' => $charge['ref'] ?? null,
                'status' => 'pending', 'amount' => $total, 'fee' => $fee,
                'va_number' => $charge['va_number'] ?? null, 'bank' => $charge['bank'] ?? null, 'qr_string' => $charge['qr_string'] ?? null,
                'deeplink' => $charge['deeplink'] ?? null, 'pay_url' => $charge['pay_url'] ?? null,
                'expires_at' => ! empty($charge['expires_at']) ? Carbon::parse($charge['expires_at']) : $expires,
            ]);
            $o->update(['channel_code' => $channel->code, 'admin_fee' => $fee, 'total' => $total, 'expires_at' => $payment->expires_at]);
            OrderEvent::create([
                'order_id' => $o->id, 'from_status' => 'pending', 'to_status' => 'pending', 'actor' => 'user',
                'reason' => 'payment_started', 'meta' => ['channel' => $channel->code, 'attempt' => $attempt],
            ]);

            return $payment;
        });
    }

    /** Membatalkan pembayaran pending (gagal menghubungi gateway tidak menghalangi pembatalan lokal). */
    public function cancel(Payment $payment): void
    {
        try {
            $this->gateway->cancel($payment->gateway_order_id);
        } catch (Throwable $e) {
            Log::warning('payment.cancel_failed', ['provider' => $payment->provider, 'exception' => get_class($e)]);
        }
        $payment->update(['status' => 'cancelled']);
    }
}
