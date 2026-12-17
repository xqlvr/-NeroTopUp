<?php

namespace Tests\Support;

use App\Services\Mock\MockPaymentGateway;
use RuntimeException;

/** Gateway yang gagal saat ditanya status (mensimulasikan gateway/jaringan bermasalah). */
class ThrowingGateway extends MockPaymentGateway
{
    public function getStatus(string $orderRef): array
    {
        throw new RuntimeException('gateway down');
    }
}
