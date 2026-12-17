<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration {
    public function up(): void
    {
        Schema::create('payment_channels', function (Blueprint $t) {
            $t->id();
            $t->string('code', 40)->unique();
            $t->string('name', 80);
            $t->string('type', 20);                          // qris | va | ewallet | cstore
            $t->string('bank', 20)->nullable();
            $t->unsignedInteger('fee_flat')->default(1000);  // biaya admin tetap (rupiah)
            $t->decimal('fee_percent', 5, 2)->default(0);    // biaya admin persen dari harga
            $t->unsignedSmallInteger('expiry_minutes')->default(60);
            $t->boolean('is_active')->default(true);
            $t->smallInteger('sort')->default(0);
            $t->timestamps();
        });

        $now = now();
        $rows = [
            ['qris', 'QRIS', 'qris', null, 60, true],
            ['bca_va', 'Virtual Account BCA', 'va', 'BCA', 60, true],
            ['bni_va', 'Virtual Account BNI', 'va', 'BNI', 60, true],
            ['bri_va', 'Virtual Account BRI', 'va', 'BRI', 60, true],
            ['mandiri_va', 'Virtual Account Mandiri', 'va', 'Mandiri', 60, true],
            ['permata_va', 'Virtual Account Permata', 'va', 'Permata', 60, true],
            ['cimb_va', 'Virtual Account CIMB Niaga', 'va', 'CIMB', 60, true],
            ['gopay', 'GoPay', 'ewallet', null, 15, true],
            ['shopeepay', 'ShopeePay', 'ewallet', null, 15, true],
            // Aktifkan setelah memastikan channel tersedia di akun gateway Anda.
            ['dana', 'DANA', 'ewallet', null, 15, false],
            ['ovo', 'OVO', 'ewallet', null, 15, false],
            ['alfamart', 'Alfamart', 'cstore', null, 60, true],
            ['indomaret', 'Indomaret', 'cstore', null, 60, true],
        ];
        foreach ($rows as $i => [$code, $name, $type, $bank, $expiry, $active]) {
            DB::table('payment_channels')->insert([
                'code' => $code, 'name' => $name, 'type' => $type, 'bank' => $bank, 'fee_flat' => 1000, 'fee_percent' => 0,
                'expiry_minutes' => $expiry, 'is_active' => $active, 'sort' => $i + 1, 'created_at' => $now, 'updated_at' => $now,
            ]);
        }

        Schema::create('payments', function (Blueprint $t) {
            $t->id();
            $t->foreignId('order_id')->constrained()->cascadeOnDelete();
            $t->unsignedSmallInteger('attempt');
            $t->string('provider', 20);
            $t->string('channel_code', 40);
            $t->string('gateway_order_id', 60)->unique();
            $t->string('provider_ref', 80)->nullable();
            $t->string('status', 20)->default('pending')->index(); // pending|paid|failed|expired|cancelled
            $t->unsignedBigInteger('amount');
            $t->unsignedBigInteger('fee')->default(0);
            $t->string('va_number', 60)->nullable();               // nomor VA / kode bayar minimarket
            $t->string('bank', 20)->nullable();
            $t->text('qr_string')->nullable();
            $t->text('deeplink')->nullable();
            $t->text('pay_url')->nullable();
            $t->timestamp('expires_at')->nullable();
            $t->timestamp('paid_at')->nullable();
            $t->timestamps();
            $t->unique(['order_id', 'attempt']);
        });

        Schema::create('payment_events', function (Blueprint $t) {
            $t->id();
            $t->string('provider', 20);
            $t->string('event_key', 120);
            $t->unsignedBigInteger('payment_id')->nullable()->index();
            $t->json('payload')->nullable();
            $t->boolean('signature_valid')->default(true);
            $t->string('outcome', 40)->nullable();
            $t->timestamp('processed_at')->nullable();
            $t->timestamp('created_at')->useCurrent();
            $t->unique(['provider', 'event_key']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('payment_events');
        Schema::dropIfExists('payments');
        Schema::dropIfExists('payment_channels');
    }
};
