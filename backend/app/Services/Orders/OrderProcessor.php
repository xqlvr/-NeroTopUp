<?php

namespace App\Services\Orders;

use App\Contracts\SupplierService;
use App\Models\Order;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Throwable;

/**
 * Memproses order yang sudah dibayar lewat SupplierService. Aman dipanggil berulang: purchase hanya dikirim sekali
 * (supplier_ref tersimpan), selanjutnya hanya cek status. Baris order dikunci selama proses.
 * (Supplier sungguhan di Tahap 4 akan memisahkan panggilan jaringan dari kunci baris.)
 */
class OrderProcessor
{
    public function __construct(private SupplierService $supplier, private OrderStateMachine $sm)
    {
    }

    /** @return string 'done' (selesai/tidak perlu apa-apa) | 'retry' (masih diproses supplier) */
    public function run(int $orderId): string
    {
        return DB::transaction(function () use ($orderId) {
            $order = Order::with('product')->whereKey($orderId)->lockForUpdate()->first();
            if (! $order) {
                return 'done';
            }
            if ($order->status === 'paid') {
                $order = $this->sm->transition($order, 'processing', 'system');
            }
            if ($order->status !== 'processing') {
                return 'done';
            }

            try {
                if (! $order->supplier_ref) {
                    $target = $order->target_user_id.($order->target_server_id ? '|'.$order->target_server_id : '');
                    $r = $this->supplier->purchase($order->public_id, $order->product?->supplier_sku ?: $order->sku, $target);
                    $order->supplier_ref = $r['supplier_ref'] ?? $order->public_id;
                } else {
                    $r = $this->supplier->status($order->public_id);
                }
            } catch (Throwable $e) {
                Log::warning('order.supplier_error', ['order' => $order->public_id, 'exception' => get_class($e)]);

                return 'retry';
            }

            $order->supplier_note = "supplier:{$r['status']}";
            $order->process_attempts = $order->process_attempts + 1;
            $order->save();

            if ($r['status'] === 'success') {
                $this->sm->transition($order, 'success', 'system');

                return 'done';
            }
            if ($r['status'] === 'failed') {
                $order->needs_refund = true; // uang sudah masuk, barang tidak terkirim
                $order->save();
                $this->sm->transition($order, 'failed', 'system', 'supplier_failed');

                return 'done';
            }

            return 'retry';
        });
    }
}
