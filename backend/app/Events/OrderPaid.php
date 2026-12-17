<?php

namespace App\Events;

/** Dikirim SETELAH transaksi database selesai, saat order berpindah ke status paid. */
class OrderPaid
{
    public function __construct(public int $orderId)
    {
    }
}
