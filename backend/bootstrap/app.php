<?php

use App\Http\Middleware\ETag;
use Illuminate\Auth\AuthenticationException;
use Illuminate\Foundation\Application;
use Illuminate\Foundation\Configuration\Exceptions;
use Illuminate\Foundation\Configuration\Middleware;
use Illuminate\Http\Request;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpKernel\Exception\NotFoundHttpException;
use Symfony\Component\HttpKernel\Exception\TooManyRequestsHttpException;

return Application::configure(basePath: dirname(__DIR__))
    ->withRouting(
        web: __DIR__.'/../routes/web.php',
        api: __DIR__.'/../routes/api.php',
        commands: __DIR__.'/../routes/console.php',
        health: '/up',
    )
    ->withMiddleware(function (Middleware $middleware) {
        $middleware->alias(['etag' => ETag::class]);
        $middleware->throttleApi();
        if ($proxies = env('TRUSTED_PROXIES')) {
            $middleware->trustProxies(at: $proxies === '*' ? '*' : explode(',', $proxies));
        }
    })
    ->withExceptions(function (Exceptions $exceptions) {
        $exceptions->shouldRenderJsonWhen(fn (Request $r, Throwable $e) => $r->is('api/*') || $r->expectsJson());

        $json = fn (string $code, string $message, int $status, array $extra = []) =>
            response()->json(['error' => ['code' => $code, 'message' => $message] + $extra], $status);

        $exceptions->render(function (ValidationException $e, Request $r) use ($json) {
            return $r->is('api/*') ? $json('validation_error', 'Data tidak valid.', 422, ['fields' => $e->errors()]) : null;
        });
        $exceptions->render(function (AuthenticationException $e, Request $r) use ($json) {
            return $r->is('api/*') ? $json('unauthenticated', 'Belum masuk atau sesi berakhir.', 401) : null;
        });
        $exceptions->render(function (TooManyRequestsHttpException $e, Request $r) use ($json) {
            return $r->is('api/*')
                ? $json('rate_limited', 'Terlalu banyak permintaan.', 429, ['retry_after' => (int) ($e->getHeaders()['Retry-After'] ?? 60)])->withHeaders($e->getHeaders())
                : null;
        });
        $exceptions->render(function (NotFoundHttpException $e, Request $r) use ($json) {
            return $r->is('api/*') ? $json('not_found', 'Data tidak ditemukan.', 404) : null;
        });
    })->create();
