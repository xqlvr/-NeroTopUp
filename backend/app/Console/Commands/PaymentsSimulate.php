<?php

namespace App\Console\Commands;

use App\Contracts\PaymentGateway;
use App\Models\Order;
use App\Models\Payment;
use App\Services\Mock\MockPaymentGateway;
use App\Services\Payments\PaymentWebhookHandler;
use Illuminate\Console\Command;
use Illuminate\Support\Str;

class PaymentsSimulate extends Command
{
    protected $signature = 'payments:simulate {order : ID order (NRF-...) atau ID gateway (NRF-...-1)}
                            {status=paid : paid|failed|expired|cancelled|pending}
                            {--event= : ID event tetap (untuk menguji webhook duplikat)}';
    protected $description = 'Mensimulasikan webhook pembayaran (hanya PAYMENT_DRIVER=mock), lewat jalur webhook yang sama dengan produksi';

    public function handle(PaymentGateway $gateway, PaymentWebhookHandler $handler): int
    {
        if (app()->isProduction() || ! $gateway instanceof MockPaymentGateway) {
            $this->error('Hanya untuk PAYMENT_DRIVER=mock di lingkungan non-produksi.');

            return self::FAILURE;
        }
        $status = (string) $this->argument('status');
        if (! in_array($status, ['paid', 'failed', 'expired', 'cancelled', 'pending'], true)) {
            $this->error('Status harus paid|failed|expired|cancelled|pending.');

            return self::FAILURE;
        }

        $ref = (string) $this->argument('order');
        $payment = Payment::where('gateway_order_id', $ref)->first();
        if (! $payment && ($order = Order::where('public_id', $ref)->first())) {
            $payment = $order->activePayment() ?? $order->payments()->latest('id')->first();
        }
        if (! $payment) {
            $this->error('Pembayaran tidak ditemukan. Pilih metode bayar di app dulu.');

            return self::FAILURE;
        }

        MockPaymentGateway::setStatus($payment->gateway_order_id, $status); // gateway "berubah status" lebih dulu
        $body = json_encode([
            'event_id' => $this->option('event') ?: (string) Str::uuid(),
            'order_ref' => $payment->gateway_order_id, 'status' => $status, 'amount' => $payment->amount,
        ]);
        $sig = hash_hmac('sha256', $body, (string) config('app.key'));

        [$code, $res] = $handler->handle('mock', $body, ['x-mock-signature' => [$sig]]);
        $this->line("Webhook mock -> HTTP $code ".json_encode($res));
        $this->line('Order '.$payment->order->public_id.' sekarang: '.$payment->order->fresh()->status);

        return $code < 300 ? self::SUCCESS : self::FAILURE;
    }
}
