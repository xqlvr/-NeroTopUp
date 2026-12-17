<?php

namespace App\Services\Payments;

use App\Contracts\PaymentGateway;
use App\Models\Payment;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Throwable;

/**
 * Urutan: provider cocok -> tanda tangan sah -> parse -> pembayaran dikenal -> nominal cocok -> anti-duplikat
 * -> ambil ulang status dari gateway (payload tidak dipercaya mentah) -> terapkan. Galat sementara = 503 supaya
 * gateway mengulang; duplikat = 200.
 */
class PaymentWebhookHandler
{
    public function __construct(private PaymentGateway $gateway, private PaymentStatusApplier $applier)
    {
    }

    /** @return array{0: int, 1: array<string, mixed>} [kode HTTP, body] */
    public function handle(string $provider, string $raw, array $headers): array
    {
        $gw = $this->gateway;
        if ($gw->name() !== $provider || ($provider === 'mock' && app()->isProduction())) {
            return [404, ['status' => 'unknown_provider']];
        }
        if (! $gw->verifyWebhook($raw, $headers)) {
            Log::warning('webhook.invalid_signature', ['provider' => $provider]);

            return [401, ['status' => 'invalid_signature']];
        }
        try {
            $n = $gw->parseNotification($raw);
        } catch (Throwable) {
            return [400, ['status' => 'bad_payload']];
        }

        $payment = Payment::where('gateway_order_id', $n['order_ref'])->first();
        if (! $payment) {
            Log::warning('webhook.unknown_order', ['provider' => $provider]);

            return [404, ['status' => 'unknown_order']];
        }
        if ($n['amount'] !== null && (int) $n['amount'] !== $payment->amount) {
            $this->record($provider, $n['event_key'], $payment->id, $raw, 'amount_mismatch');
            Log::error('webhook.amount_mismatch', ['provider' => $provider, 'payment_id' => $payment->id]);

            return [422, ['status' => 'amount_mismatch']];
        }

        try {
            [$code, $body, $outcome] = DB::transaction(function () use ($provider, $n, $payment, $raw, $gw) {
                if ($this->record($provider, $n['event_key'], $payment->id, $raw, null) === 0) {
                    return [200, ['status' => 'duplicate'], null];
                }
                $status = $gw->getStatus($payment->gateway_order_id)['status'];
                $outcome = $this->applier->apply($payment, $status, 'webhook', ['event' => $n['event_key']]);
                DB::table('payment_events')->where('provider', $provider)->where('event_key', $n['event_key'])
                    ->update(['outcome' => $outcome, 'processed_at' => now()]);

                return [200, ['status' => 'ok', 'outcome' => $outcome], $outcome];
            });
        } catch (Throwable $e) {
            // Transaksi di-rollback, termasuk baris anti-duplikat: percobaan ulang dari gateway akan diproses.
            Log::error('webhook.processing_failed', ['provider' => $provider, 'exception' => get_class($e)]);

            return [503, ['status' => 'retry_later']];
        }

        if ($outcome !== null) {
            $this->applier->notify($outcome, $payment);
        }

        return [$code, $body];
    }

    private function record(string $provider, string $eventKey, int $paymentId, string $raw, ?string $outcome): int
    {
        return DB::table('payment_events')->insertOrIgnore([
            'provider' => $provider, 'event_key' => $eventKey, 'payment_id' => $paymentId,
            'payload' => json_encode(json_decode($raw, true) ?? ['raw_length' => strlen($raw)]), 'signature_valid' => true,
            'outcome' => $outcome, 'processed_at' => $outcome ? now() : null,
        ]);
    }
}
