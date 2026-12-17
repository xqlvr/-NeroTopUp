<?php

namespace App\Contracts;

use DateTimeInterface;

/**
 * Adapter gateway pembayaran. Implementasi: MockPaymentGateway (default, tanpa jaringan) dan, bila dipasang,
 * MidtransGateway (sandbox). Menukar gateway = menambah kelas + satu baris di AppServiceProvider.
 */
interface PaymentGateway
{
    /** 'mock' | 'midtrans' | ... (sama dengan segmen URL /webhooks/{provider}). */
    public function name(): string;

    /**
     * @param  string  $orderRef  ID order di sisi gateway (unik per percobaan bayar)
     * @return array{ref: ?string, status: string, amount: int, channel: string, va_number: ?string, bank: ?string, qr_string: ?string, deeplink: ?string, pay_url: ?string, expires_at: ?string}
     */
    public function createCharge(string $orderRef, int $amount, string $channel, array $customer = [], ?DateTimeInterface $expiresAt = null): array;

    /** Status AUTORITATIF dari gateway. @return array{ref: string, status: string} status: pending|paid|failed|expired|cancelled */
    public function getStatus(string $orderRef): array;

    public function cancel(string $orderRef): void;

    /** Verifikasi tanda tangan webhook terhadap body mentah. */
    public function verifyWebhook(string $rawBody, array $headers): bool;

    /** @return array{event_key: string, order_ref: string, status: string, amount: ?int, provider_ref: ?string} */
    public function parseNotification(string $rawBody): array;
}
