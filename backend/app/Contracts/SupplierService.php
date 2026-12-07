<?php

namespace App\Contracts;

interface SupplierService
{
    /** @return list<array{supplier_sku: string, name: string, cost_price: int, active: bool}> */
    public function syncProducts(): array;

    /** Nama pemain bila supplier mendukung; null bila tidak didukung/tidak ditemukan. */
    public function checkNickname(string $gameSlug, string $userId, ?string $serverId): ?string;

    /** @return array{ref: string, status: string, supplier_ref: ?string} status: processing|success|failed */
    public function purchase(string $refId, string $supplierSku, string $target): array;

    /** @return array{ref: string, status: string, supplier_ref: ?string} */
    public function status(string $refId): array;

    public function balance(): int;
}
