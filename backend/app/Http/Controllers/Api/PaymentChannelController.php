<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\PaymentChannel;
use Illuminate\Http\JsonResponse;

class PaymentChannelController extends Controller
{
    public function index(): JsonResponse
    {
        $rows = PaymentChannel::where('is_active', true)->orderBy('sort')->get()->map(fn (PaymentChannel $c) => [
            'code' => $c->code, 'name' => $c->name, 'type' => $c->type, 'bank' => $c->bank,
            'fee_flat' => $c->fee_flat, 'fee_percent' => (float) $c->fee_percent, 'expiry_minutes' => $c->expiry_minutes,
        ])->values();

        return response()->json(['data' => $rows]);
    }
}
