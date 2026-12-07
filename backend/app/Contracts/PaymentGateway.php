<?php

namespace App\Contracts;

interface PaymentGateway
{
    /** @return array{ref: string, status: string, amount: int, method: string, qr_string: ?string, pay_url: ?string, expires_at: string} */
    public function createCharge(string $orderRef, int $amount, string $method, array $customer = []): array;

    /** @return array{ref: string, status: string} status: pending|paid|failed|expired */
    public function getStatus(string $ref): array;

    /** Verifikasi signature webhook dari gateway terhadap body mentah. */
    public function verifyWebhook(string $rawBody, array $headers): bool;
}
