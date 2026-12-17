<?php

namespace App\Listeners;

use App\Events\OrderPaid;
use App\Jobs\ProcessOrder;

class QueueOrderProcessing
{
    public function handle(OrderPaid $event): void
    {
        ProcessOrder::dispatch($event->orderId);
    }
}
