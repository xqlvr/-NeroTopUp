<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration {
    public function up(): void
    {
        Schema::create('orders', function (Blueprint $t) {
            $t->id();
            $t->string('public_id', 40)->unique();
            $t->foreignId('user_id')->constrained();
            $t->foreignId('game_id')->constrained();
            $t->foreignId('product_id')->constrained();
            // snapshot saat pesanan dibuat (harga/nama produk bisa berubah kemudian)
            $t->string('game_slug', 80);
            $t->string('game_name', 120);
            $t->string('sku', 160);
            $t->string('product_name', 160);
            $t->string('target_user_id', 40);
            $t->string('target_server_id', 20)->nullable();
            $t->string('nickname', 80)->nullable();
            $t->unsignedBigInteger('price');
            $t->unsignedBigInteger('admin_fee')->default(0);
            $t->unsignedBigInteger('total');
            $t->string('status', 20)->default('pending')->index(); // pending|paid|processing|success|failed|expired|refunded
            $t->string('channel_code', 40)->nullable();
            $t->string('idempotency_key', 64);
            $t->char('request_hash', 64);
            $t->string('claim_key', 200)->nullable();              // bonus top up pertama: sekali per ID
            $t->timestamp('expires_at')->nullable()->index();
            $t->timestamp('paid_at')->nullable();
            $t->timestamp('completed_at')->nullable();
            $t->string('failure_reason', 80)->nullable();
            $t->boolean('needs_refund')->default(false);
            $t->string('supplier_ref', 80)->nullable();
            $t->string('supplier_note', 200)->nullable();
            $t->unsignedSmallInteger('process_attempts')->default(0);
            $t->timestamps();
            $t->unique(['user_id', 'idempotency_key']);
            $t->index(['user_id', 'id']);
        });

        // Satu klaim bonus pertama per (game, ID, server, produk) untuk order yang sudah dibayar.
        DB::statement("CREATE UNIQUE INDEX orders_claim_active_unique ON orders (claim_key) WHERE claim_key IS NOT NULL AND status IN ('paid','processing','success')");

        Schema::create('order_events', function (Blueprint $t) {
            $t->id();
            $t->foreignId('order_id')->constrained()->cascadeOnDelete();
            $t->string('from_status', 20)->nullable();
            $t->string('to_status', 20);
            $t->string('actor', 20);                                // user|webhook|system|scheduler|admin
            $t->string('reason', 80)->nullable();
            $t->json('meta')->nullable();
            $t->timestamp('created_at')->useCurrent();
            $t->index(['order_id', 'id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('order_events');
        Schema::dropIfExists('orders');
    }
};
