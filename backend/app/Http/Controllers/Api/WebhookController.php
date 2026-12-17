<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Services\Payments\PaymentWebhookHandler;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class WebhookController extends Controller
{
    public function handle(Request $request, string $provider, PaymentWebhookHandler $handler): JsonResponse
    {
        [$code, $body] = $handler->handle($provider, $request->getContent(), $request->headers->all());

        return response()->json($body, $code);
    }
}
