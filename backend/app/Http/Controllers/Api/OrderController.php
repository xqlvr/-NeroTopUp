<?php

namespace App\Http\Controllers\Api;

use App\Exceptions\ApiError;
use App\Http\Controllers\Controller;
use App\Models\Order;
use App\Models\PaymentChannel;
use App\Services\Orders\OrderService;
use App\Services\Payments\QuoteService;
use App\Support\Presenter;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class OrderController extends Controller
{
    private function find(Request $request, string $id): Order
    {
        return Order::where('public_id', $id)->where('user_id', $request->user()->id)->firstOrFail();
    }

    public function index(Request $request): JsonResponse
    {
        $q = Order::where('user_id', $request->user()->id)->orderByDesc('id');
        if ($status = $request->query('status')) {
            $q->where('status', $status);
        }
        $p = $q->paginate(min(max((int) $request->query('per_page', 20), 1), 50));

        return response()->json([
            'data' => $p->getCollection()->map(fn ($o) => Presenter::order($o))->values(),
            'meta' => ['page' => $p->currentPage(), 'per_page' => $p->perPage(), 'total' => $p->total(), 'last_page' => $p->lastPage()],
        ]);
    }

    public function store(Request $request, OrderService $service): JsonResponse
    {
        $key = $request->header('Idempotency-Key');
        if (! is_string($key) || ! preg_match('/^[A-Za-z0-9_-]{8,64}$/', $key)) {
            throw new ApiError('idempotency_key_required', 'Header Idempotency-Key (8-64 karakter huruf/angka/-/_) wajib diisi.');
        }
        $data = $request->validate([
            'sku' => ['required', 'string', 'max:160'],
            'target_user_id' => ['required', 'string', 'max:40'],
            'target_server_id' => ['nullable', 'string', 'max:20'],
        ]);
        [$order, $replayed] = $service->create($request->user(), $key, $data);

        return response()->json(['data' => Presenter::order($order)], $replayed ? 200 : 201)
            ->header('Idempotent-Replayed', $replayed ? 'true' : 'false');
    }

    public function show(Request $request, string $id): JsonResponse
    {
        return response()->json(['data' => Presenter::order($this->find($request, $id))]);
    }

    /** Channel aktif beserta biaya admin dan total untuk order ini. */
    public function channels(Request $request, string $id, QuoteService $quote): JsonResponse
    {
        $o = $this->find($request, $id);
        $rows = PaymentChannel::where('is_active', true)->orderBy('sort')->get()->map(function (PaymentChannel $c) use ($o, $quote) {
            $fee = $quote->fee($o->price, $c);

            return ['code' => $c->code, 'name' => $c->name, 'type' => $c->type, 'bank' => $c->bank,
                'fee' => $fee, 'total' => $o->price + $fee, 'expiry_minutes' => $c->expiry_minutes];
        })->values();

        return response()->json(['data' => $rows]);
    }
}
