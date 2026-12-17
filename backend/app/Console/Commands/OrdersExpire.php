<?php

namespace App\Console\Commands;

use App\Models\Order;
use App\Services\Orders\IllegalTransition;
use App\Services\Orders\OrderStateMachine;
use App\Services\Payments\PaymentReconciler;
use Illuminate\Console\Command;

class OrdersExpire extends Command
{
    protected $signature = 'orders:expire';
    protected $description = 'Mengakhiri order pending yang melewati batas waktu (cek dulu ke gateway: yang sudah dibayar tidak dikedaluwarsakan)';

    public function handle(PaymentReconciler $reconciler, OrderStateMachine $sm): int
    {
        $n = 0;
        Order::where('status', 'pending')->where('expires_at', '<', now())->orderBy('id')->chunkById(100, function ($orders) use ($reconciler, $sm, &$n) {
            foreach ($orders as $o) {
                $payment = $o->activePayment();
                if ($payment) {
                    $reconciler->reconcile($payment, expireIfPending: true);
                } else {
                    try {
                        $sm->transition($o, 'expired', 'scheduler', 'expired_unpaid');
                    } catch (IllegalTransition) {
                        continue; // keburu berubah
                    }
                }
                $n++;
            }
        });
        $this->info("Order diproses: $n");

        return self::SUCCESS;
    }
}
