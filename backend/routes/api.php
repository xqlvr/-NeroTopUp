<?php

use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\CatalogController;
use App\Http\Controllers\Api\OrderController;
use App\Http\Controllers\Api\PaymentChannelController;
use App\Http\Controllers\Api\PaymentController;
use App\Http\Controllers\Api\WebhookController;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->group(function () {
    Route::get('health', fn () => response()->json(['status' => 'ok', 'time' => now()->toIso8601String()]));

    Route::prefix('auth')->group(function () {
        Route::post('otp/request', [AuthController::class, 'requestOtp']);
        Route::post('otp/verify', [AuthController::class, 'verifyOtp']);
        Route::post('refresh', [AuthController::class, 'refresh']);
        Route::post('logout', [AuthController::class, 'logout'])->middleware('auth:sanctum');
    });

    Route::middleware('auth:sanctum')->group(function () {
        Route::get('me', [AuthController::class, 'me']);
        Route::patch('me', [AuthController::class, 'updateMe']);

        Route::get('payment-channels', [PaymentChannelController::class, 'index']);
        Route::get('orders', [OrderController::class, 'index']);
        Route::post('orders', [OrderController::class, 'store'])->middleware('throttle:orders');
        Route::get('orders/{id}', [OrderController::class, 'show'])->where('id', 'NRF-[A-Za-z0-9]+');
        Route::get('orders/{id}/channels', [OrderController::class, 'channels'])->where('id', 'NRF-[A-Za-z0-9]+');
        Route::post('orders/{id}/pay', [PaymentController::class, 'pay'])->middleware('throttle:orders')->where('id', 'NRF-[A-Za-z0-9]+');
    });

    // Publik: diamankan oleh tanda tangan gateway, bukan token pengguna.
    Route::post('webhooks/{provider}', [WebhookController::class, 'handle']);

    Route::prefix('catalog')->middleware('etag')->group(function () {
        Route::get('categories', [CatalogController::class, 'categories']);
        Route::get('games', [CatalogController::class, 'games']);
        Route::get('games/{slug}', [CatalogController::class, 'show']);
    });
});
