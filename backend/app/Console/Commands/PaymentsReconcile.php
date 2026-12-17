<?php

namespace App\Console\Commands;

use App\Models\Payment;
use App\Services\Payments\PaymentReconciler;
use Illuminate\Console\Command;

class PaymentsReconcile extends Command
{
    protected $signature = 'payments:reconcile';
    protected $description = 'Menanyakan status ke gateway untuk pembayaran pending yang sudah cukup lama (webhook mungkin hilang)';

    public function handle(PaymentReconciler $reconciler): int
    {
        $cut = now()->subMinutes((int) config('nerofy.payments.reconcile_after_minutes'));
        $n = 0;
        Payment::where('status', 'pending')->where('created_at', '<', $cut)->orderBy('id')->chunkById(100, function ($payments) use ($reconciler, &$n) {
            foreach ($payments as $p) {
                $reconciler->reconcile($p);
                $n++;
            }
        });
        $this->info("Pembayaran dicek: $n");

        return self::SUCCESS;
    }
}
