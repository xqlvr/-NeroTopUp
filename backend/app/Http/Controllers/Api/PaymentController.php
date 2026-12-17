<?php

namespace App\Http\Controllers\Api;

use App\Exceptions\ApiError;
use App\Http\Controllers\Controller;
use App\Models\Order;
use App\Models\PaymentChannel;
use App\Services\Payments\PaymentService;
use App\Support\Presenter;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class PaymentController extends Controller
{
    public function pay(Request $request, string $id, PaymentService $service): JsonResponse
    {
        $data = $request->validate(['channel' => ['required', 'string', 'max:40']]);
        $order = Order::where('public_id', $id)->where('user_id', $request->user()->id)->firstOrFail();
        $channel = PaymentChannel::where('code', $data['channel'])->first();
        if (! $channel || ! $channel->is_active) {
            throw new ApiError('channel_unavailable', 'Metode pembayaran tidak tersedia.');
        }
        $service->start($order, $channel);

        return response()->json(['data' => Presenter::order($order->fresh())]);
    }
}
