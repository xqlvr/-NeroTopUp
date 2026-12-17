<?php

namespace App\Jobs;

use App\Services\Orders\OrderProcessor;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Bus\Dispatchable;
use Illuminate\Queue\InteractsWithQueue;
use Illuminate\Queue\SerializesModels;
use Illuminate\Support\Facades\Log;

class ProcessOrder implements ShouldQueue
{
    use Dispatchable, InteractsWithQueue, Queueable, SerializesModels;

    public int $tries = 1;

    public function __construct(public int $orderId, public int $attempt = 0)
    {
    }

    public function handle(OrderProcessor $processor): void
    {
        if ($processor->run($this->orderId) !== 'retry') {
            return;
        }
        if ($this->attempt + 1 >= (int) config('nerofy.supplier_poll.max_attempts')) {
            // Tetap "processing": perlu ditinjau admin (Tahap 5). Tidak ditandai gagal agar tidak ada refund keliru.
            Log::error('order.supplier_timeout', ['order_id' => $this->orderId]);

            return;
        }
        self::dispatch($this->orderId, $this->attempt + 1)->delay(now()->addSeconds((int) config('nerofy.supplier_poll.delay_seconds')));
    }
}
