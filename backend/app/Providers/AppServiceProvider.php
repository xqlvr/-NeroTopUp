<?php

namespace App\Providers;

use App\Contracts\PaymentGateway;
use App\Events\OrderPaid;
use App\Listeners\QueueOrderProcessing;
use App\Contracts\SupplierService;
use App\Services\Mock\MockPaymentGateway;
use App\Services\Mock\MockSupplierService;
use App\Services\Payments\MidtransGateway;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Event;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;
use RuntimeException;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        // Tahap 3 dan 4 cukup menambah driver baru di sini + env, tanpa mengubah pemanggil.
        $this->app->bind(PaymentGateway::class, fn () => match (config('nerofy.payment_driver')) {
            'mock' => new MockPaymentGateway(),
            'midtrans' => new MidtransGateway((string) config('payments.midtrans.server_key'), config('payments.midtrans.signature_secret'), (string) config('payments.midtrans.base_url')),
            default => throw new RuntimeException('PAYMENT_DRIVER tidak dikenal: '.config('nerofy.payment_driver')),
        });
        $this->app->bind(SupplierService::class, fn () => match (config('nerofy.supplier_driver')) {
            'mock' => new MockSupplierService(),
            default => throw new RuntimeException('SUPPLIER_DRIVER tidak dikenal: '.config('nerofy.supplier_driver')),
        });
    }

    public function boot(): void
    {
        Event::listen(OrderPaid::class, QueueOrderProcessing::class);

        RateLimiter::for('orders', fn (Request $r) => Limit::perMinute(30)->by($r->user()?->id ?: $r->ip()));
        RateLimiter::for('api', fn (Request $r) => Limit::perMinute(120)->by($r->user()?->id ?: $r->ip()));

        if ($this->app->isProduction() && in_array(config('mail.default'), ['log', 'array'], true)) {
            Log::critical('MAIL_MAILER belum dikonfigurasi untuk produksi: kode OTP tidak akan sampai ke pengguna.');
        }
    }
}
