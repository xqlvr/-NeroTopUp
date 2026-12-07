<?php

namespace App\Services\Mock;

use App\Contracts\PaymentGateway;

/** Mock deterministik untuk dev/tes. Tidak ada transaksi nyata. */
class MockPaymentGateway implements PaymentGateway
{
    public function createCharge(string $orderRef, int $amount, string $method, array $customer = []): array
    {
        return [
            'ref' => 'MOCK-'.$orderRef, 'status' => 'pending', 'amount' => $amount, 'method' => $method,
            'qr_string' => $method === 'qris' ? 'MOCK-QR-'.$orderRef : null, 'pay_url' => null,
            'expires_at' => now()->addMinutes(30)->toIso8601String(),
        ];
    }

    public function getStatus(string $ref): array
    {
        return ['ref' => $ref, 'status' => 'pending'];
    }

    public function verifyWebhook(string $rawBody, array $headers): bool
    {
        $sig = $headers['x-mock-signature'][0] ?? $headers['X-Mock-Signature'] ?? '';
        $sig = is_array($sig) ? ($sig[0] ?? '') : $sig;

        return hash_equals(hash_hmac('sha256', $rawBody, (string) config('app.key')), (string) $sig);
    }
}
