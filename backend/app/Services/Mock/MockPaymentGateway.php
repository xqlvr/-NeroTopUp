<?php

namespace App\Services\Mock;

use App\Contracts\PaymentGateway;
use DateTimeInterface;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Cache;
use InvalidArgumentException;

/**
 * Gateway tiruan untuk dev dan tes: tanpa jaringan, tanpa uang. Status per order disimpan di cache supaya
 * getStatus() mencerminkan hasil `php artisan payments:simulate` (seperti gateway sungguhan).
 */
class MockPaymentGateway implements PaymentGateway
{
    private const EWALLETS = ['gopay', 'shopeepay', 'dana', 'ovo'];
    private const STORES = ['alfamart', 'indomaret'];
    private const STATUSES = ['pending', 'paid', 'failed', 'expired', 'cancelled'];

    public function name(): string
    {
        return 'mock';
    }

    private static function key(string $orderRef): string
    {
        return 'mock_gateway:status:'.$orderRef;
    }

    public static function setStatus(string $orderRef, string $status): void
    {
        Cache::put(self::key($orderRef), $status, now()->addDays(2));
    }

    public function createCharge(string $orderRef, int $amount, string $channel, array $customer = [], ?DateTimeInterface $expiresAt = null): array
    {
        self::setStatus($orderRef, 'pending');
        $expires = $expiresAt ? Carbon::instance($expiresAt) : now()->addMinutes(60);
        $num = str_pad((string) crc32($orderRef.'|'.$channel), 10, '0', STR_PAD_LEFT);
        $out = [
            'ref' => 'MOCK-'.$orderRef, 'status' => 'pending', 'amount' => $amount, 'channel' => $channel,
            'va_number' => null, 'bank' => null, 'qr_string' => null, 'deeplink' => null, 'pay_url' => null,
            'expires_at' => $expires->toIso8601String(),
        ];
        if (str_ends_with($channel, '_va')) {
            $out['va_number'] = '88'.$num;
            $out['bank'] = strtoupper(substr($channel, 0, -3));
        } elseif ($channel === 'qris') {
            $out['qr_string'] = "MOCK-QRIS|$orderRef|$amount";
        } elseif (in_array($channel, self::EWALLETS, true)) {
            $out['deeplink'] = "nerofy-mock://pay/$orderRef";
        } elseif (in_array($channel, self::STORES, true)) {
            $out['va_number'] = 'MOCK'.$num;
            $out['bank'] = strtoupper($channel);
        }

        return $out;
    }

    public function getStatus(string $orderRef): array
    {
        return ['ref' => 'MOCK-'.$orderRef, 'status' => (string) Cache::get(self::key($orderRef), 'pending')];
    }

    public function cancel(string $orderRef): void
    {
        self::setStatus($orderRef, 'cancelled');
    }

    public function verifyWebhook(string $rawBody, array $headers): bool
    {
        $sig = $headers['x-mock-signature'] ?? $headers['X-Mock-Signature'] ?? '';
        $sig = is_array($sig) ? ($sig[0] ?? '') : $sig;

        return hash_equals(hash_hmac('sha256', $rawBody, (string) config('app.key')), (string) $sig);
    }

    public function parseNotification(string $rawBody): array
    {
        $j = json_decode($rawBody, true);
        if (! is_array($j) || ! isset($j['order_ref'], $j['status']) || ! in_array($j['status'], self::STATUSES, true)) {
            throw new InvalidArgumentException('Payload mock tidak valid');
        }

        return [
            'event_key' => (string) ($j['event_id'] ?? hash('sha256', $rawBody)),
            'order_ref' => (string) $j['order_ref'],
            'status' => $j['status'],
            'amount' => isset($j['amount']) ? (int) $j['amount'] : null,
            'provider_ref' => null,
        ];
    }
}
