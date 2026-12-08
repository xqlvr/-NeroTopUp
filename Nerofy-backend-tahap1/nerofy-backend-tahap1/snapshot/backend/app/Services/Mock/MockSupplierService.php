<?php

namespace App\Services\Mock;

use App\Contracts\SupplierService;

class MockSupplierService implements SupplierService
{
    public function syncProducts(): array
    {
        return [];
    }

    public function checkNickname(string $gameSlug, string $userId, ?string $serverId): ?string
    {
        return 'MockPlayer-'.substr($userId, -4);
    }

    public function purchase(string $refId, string $supplierSku, string $target): array
    {
        return ['ref' => $refId, 'status' => 'processing', 'supplier_ref' => 'MOCK-SUP-'.substr(md5($refId), 0, 8)];
    }

    public function status(string $refId): array
    {
        return ['ref' => $refId, 'status' => 'success', 'supplier_ref' => 'MOCK-SUP-'.substr(md5($refId), 0, 8)];
    }

    public function balance(): int
    {
        return 25_000_000;
    }
}
