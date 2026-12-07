<?php

use App\Http\Controllers\Api\CatalogController;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->group(function () {
    Route::get('health', fn () => response()->json(['status' => 'ok', 'time' => now()->toIso8601String()]));

    Route::prefix('catalog')->middleware('etag')->group(function () {
        Route::get('categories', [CatalogController::class, 'categories']);
        Route::get('games', [CatalogController::class, 'games']);
        Route::get('games/{slug}', [CatalogController::class, 'show']);
    });
});
