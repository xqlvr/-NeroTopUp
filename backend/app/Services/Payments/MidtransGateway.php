<?php

namespace App\Services\Payments;

use App\Contracts\PaymentGateway;
use DateTimeInterface;
use Illuminate\Http\Client\PendingRequest;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Http;
use InvalidArgumentException;
use RuntimeException;

/**
 * Adapter Midtrans Core API, SANDBOX SAJA. Sengaja menolak Server Key selain "SB-Mid-server-..." dan base URL
 * non-sandbox: pembayaran produksi baru boleh diaktifkan di Tahap 4 (dengan perubahan kode + tinjauan).
 */
class MidtransGateway implements PaymentGateway
{
    private const BANKS = ['bca_va' => 'bca', 'bni_va' => 'bni', 'bri_va' => 'bri', 'cimb_va' => 'cimb', 'permata_va' => 'permata'];

    public function __construct(private string $serverKey, private ?string $signatureSecret = null, private string $baseUrl = 'https://api.sandbox.midtrans.com')
    {
        if (config('nerofy.live_payments')) {
            throw new RuntimeException('live_payments tidak boleh aktif sebelum Tahap 4.');
        }
        if (! str_starts_with($serverKey, 'SB-Mid-server-')) {
            throw new RuntimeException('MidtransGateway hanya menerima Server Key SANDBOX (diawali SB-Mid-server-). Pembayaran produksi baru diaktifkan di Tahap 4.');
        }
        if (! str_contains($baseUrl, 'sandbox')) {
            throw new RuntimeException('Base URL Midtrans harus sandbox.');
        }
        $this->baseUrl = rtrim($baseUrl, '/');
    }

    public function name(): string
    {
        return 'midtrans';
    }

    private function http(): PendingRequest
    {
        return Http::withBasicAuth($this->serverKey, '')->acceptJson()->asJson()->timeout(15);
    }

    public static function mapStatus(string $transactionStatus, ?string $fraudStatus = null): string
    {
        return match ($transactionStatus) {
            'settlement' => 'paid',
            'capture' => ($fraudStatus === null || $fraudStatus === 'accept') ? 'paid' : 'pending',
            'deny', 'failure' => 'failed',
            'cancel' => 'cancelled',
            'expire' => 'expired',
            'refund', 'partial_refund', 'chargeback', 'partial_chargeback' => 'paid', // sudah pernah dibayar: tidak mundur
            default => 'pending',
        };
    }

    /** @return array<string, mixed> bagian payload khusus channel */
    private function channelPayload(string $channel): array
    {
        if (isset(self::BANKS[$channel])) {
            return ['payment_type' => 'bank_transfer', 'bank_transfer' => ['bank' => self::BANKS[$channel]]];
        }

        return match ($channel) {
            'mandiri_va' => ['payment_type' => 'echannel', 'echannel' => ['bill_info1' => 'Pembayaran:', 'bill_info2' => 'Nerofy']],
            'qris' => ['payment_type' => 'qris', 'qris' => ['acquirer' => 'gopay']],
            'gopay' => ['payment_type' => 'gopay', 'gopay' => ['enable_callback' => true, 'callback_url' => rtrim((string) config('app.url'), '/').'/payment/return']],
            'shopeepay' => ['payment_type' => 'shopeepay', 'shopeepay' => ['callback_url' => rtrim((string) config('app.url'), '/').'/payment/return']],
            'alfamart', 'indomaret' => ['payment_type' => 'cstore', 'cstore' => ['store' => $channel, 'message' => 'Nerofy']],
            default => throw new RuntimeException("Channel belum didukung Midtrans: $channel"),
        };
    }

    public function createCharge(string $orderRef, int $amount, string $channel, array $customer = [], ?DateTimeInterface $expiresAt = null): array
    {
        $minutes = $expiresAt ? max(1, (int) ceil((Carbon::instance($expiresAt)->getTimestamp() - time()) / 60)) : 60;
        $payload = $this->channelPayload($channel) + [
            'transaction_details' => ['order_id' => $orderRef, 'gross_amount' => $amount],
            'custom_expiry' => ['expiry_duration' => $minutes, 'unit' => 'minute'],
        ];
        if (! empty($customer['email'])) {
            $payload['customer_details'] = ['first_name' => (string) ($customer['name'] ?? 'Pelanggan'), 'email' => $customer['email']];
        }

        $res = $this->http()->post($this->baseUrl.'/v2/charge', $payload);
        $j = $res->json();
        if (! is_array($j) || ! in_array((string) ($j['status_code'] ?? ''), ['200', '201'], true)) {
            throw new RuntimeException('Midtrans charge gagal (status '.($j['status_code'] ?? $res->status()).')');
        }

        $expiry = isset($j['expiry_time'])
            ? Carbon::parse($j['expiry_time'], 'Asia/Jakarta')->toIso8601String()
            : ($expiresAt ? Carbon::instance($expiresAt)->toIso8601String() : null);
        $out = [
            'ref' => $j['transaction_id'] ?? null, 'status' => 'pending', 'amount' => $amount, 'channel' => $channel,
            'va_number' => null, 'bank' => null, 'qr_string' => $j['qr_string'] ?? null, 'deeplink' => null, 'pay_url' => null,
            'expires_at' => $expiry,
        ];
        if (isset($j['va_numbers'][0])) {
            $out['va_number'] = $j['va_numbers'][0]['va_number'] ?? null;
            $out['bank'] = strtoupper((string) ($j['va_numbers'][0]['bank'] ?? ''));
        } elseif (isset($j['permata_va_number'])) {
            $out['va_number'] = $j['permata_va_number'];
            $out['bank'] = 'PERMATA';
        } elseif (isset($j['bill_key'])) {
            $out['va_number'] = $j['bill_key'];
            $out['bank'] = 'MANDIRI (kode '.($j['biller_code'] ?? '').')';
        } elseif (isset($j['payment_code'])) {
            $out['va_number'] = $j['payment_code'];
            $out['bank'] = strtoupper((string) ($j['store'] ?? $channel));
        }
        foreach ($j['actions'] ?? [] as $a) {
            if (($a['name'] ?? '') === 'deeplink-redirect') {
                $out['deeplink'] = $a['url'] ?? null;
            } elseif (($a['name'] ?? '') === 'generate-qr-code') {
                $out['pay_url'] = $a['url'] ?? null;
            }
        }

        return $out;
    }

    public function getStatus(string $orderRef): array
    {
        $j = $this->http()->get($this->baseUrl.'/v2/'.rawurlencode($orderRef).'/status')->json();
        if (! is_array($j) || ! isset($j['transaction_status'])) {
            throw new RuntimeException('Status Midtrans tidak tersedia untuk '.$orderRef);
        }

        return ['ref' => $orderRef, 'status' => self::mapStatus((string) $j['transaction_status'], $j['fraud_status'] ?? null)];
    }

    public function cancel(string $orderRef): void
    {
        $this->http()->post($this->baseUrl.'/v2/'.rawurlencode($orderRef).'/cancel');
    }

    /** SHA512(order_id + status_code + gross_amount + Signature Secret Key), dibandingkan waktu-konstan. */
    public function verifyWebhook(string $rawBody, array $headers): bool
    {
        $j = json_decode($rawBody, true);
        if (! is_array($j) || ! isset($j['order_id'], $j['status_code'], $j['gross_amount'], $j['signature_key'])) {
            return false;
        }
        $secret = $this->signatureSecret !== null && $this->signatureSecret !== '' ? $this->signatureSecret : $this->serverKey;
        $expected = hash('sha512', $j['order_id'].$j['status_code'].$j['gross_amount'].$secret);

        return hash_equals($expected, strtolower((string) $j['signature_key']));
    }

    public function parseNotification(string $rawBody): array
    {
        $j = json_decode($rawBody, true);
        if (! is_array($j) || ! isset($j['order_id'], $j['transaction_status'], $j['gross_amount'])) {
            throw new InvalidArgumentException('Payload Midtrans tidak valid');
        }

        return [
            'event_key' => ($j['transaction_id'] ?? $j['order_id']).'|'.$j['transaction_status'].'|'.($j['fraud_status'] ?? '').'|'.($j['status_code'] ?? ''),
            'order_ref' => (string) $j['order_id'],
            'status' => self::mapStatus((string) $j['transaction_status'], $j['fraud_status'] ?? null),
            'amount' => (int) floor((float) $j['gross_amount']),
            'provider_ref' => $j['transaction_id'] ?? null,
        ];
    }
}
