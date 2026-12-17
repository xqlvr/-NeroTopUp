<?php

namespace App\Services\Mock;

use App\Contracts\SupplierService;
use Illuminate\Support\Facades\Cache;

/**
 * Supplier tiruan (TIDAK mengirim apa pun). Skenario uji lewat ID pemain (angka terakhir):
 *   ...0000 -> gagal permanen (menguji alur gagal + refund)   ...9999 -> macet "processing" (menguji timeout)
 *   lainnya -> purchase = processing, status berikutnya = success
 */
class MockSupplierService implements SupplierService
{
    private static function key(string $refId): string
    {
        return 'mock_supplier:'.$refId;
    }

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
        $uid = explode('|', $target)[0];
        $ref = 'MOCK-SUP-'.substr(md5($refId), 0, 8);
        if (str_ends_with($uid, '0000')) {
            Cache::put(self::key($refId), 'failed', now()->addDays(2));

            return ['ref' => $refId, 'status' => 'failed', 'supplier_ref' => $ref];
        }
        Cache::put(self::key($refId), str_ends_with($uid, '9999') ? 'stuck' : 'success', now()->addDays(2));

        return ['ref' => $refId, 'status' => 'processing', 'supplier_ref' => $ref];
    }

    public function status(string $refId): array
    {
        $s = Cache::get(self::key($refId), 'success');
        $status = match ($s) { 'failed' => 'failed', 'stuck' => 'processing', default => 'success' };

        return ['ref' => $refId, 'status' => $status, 'supplier_ref' => 'MOCK-SUP-'.substr(md5($refId), 0, 8)];
    }

    public function balance(): int
    {
        return 25_000_000;
    }
}
