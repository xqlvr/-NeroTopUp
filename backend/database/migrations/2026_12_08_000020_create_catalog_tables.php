<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration {
    public function up(): void
    {
        Schema::create('categories', function (Blueprint $t) {
            $t->id();
            $t->string('slug', 80)->unique();
            $t->string('name', 80);
            $t->unsignedSmallInteger('sort')->default(0);
            $t->timestamps();
        });

        Schema::create('games', function (Blueprint $t) {
            $t->id();
            $t->foreignId('category_id')->constrained();
            $t->string('slug', 80)->unique();
            $t->string('name', 120);
            $t->text('description')->nullable();
            $t->string('id_label', 60)->default('User ID');
            $t->string('id_regex', 200)->default('^.+$');
            $t->boolean('needs_server')->default(false);
            $t->boolean('popular')->default(false);
            $t->boolean('is_active')->default(false);
            $t->char('color', 7)->nullable();
            $t->string('image_path')->nullable();
            $t->string('hero_path')->nullable();
            $t->integer('sort')->default(0);
            $t->timestamps();
            $t->index(['is_active', 'sort']);
        });

        Schema::create('products', function (Blueprint $t) {
            $t->id();
            $t->foreignId('game_id')->constrained()->cascadeOnDelete();
            $t->string('sku', 160)->unique();               // stabil, tidak pernah ditulis ulang importer
            $t->string('supplier_sku', 120)->nullable()->unique();
            $t->string('import_key', 300)->unique();        // game|kind|label: kunci pencocokan importer
            $t->string('legacy_id', 100)->nullable();       // id lama prototype (<game>-<index>)
            $t->string('name', 160);
            $t->string('kind', 20);                         // first_topup | pass | regular
            $t->boolean('is_first_topup')->default(false);
            $t->unsignedBigInteger('price');                // harga jual (rupiah)
            // ESTIMASI sampai Tahap 4 (sinkron supplier): nilai awal dari importer = harga jual / (1 + margin).
            // BUKAN harga modal sebenarnya; jangan dipakai untuk laporan laba.
            $t->unsignedBigInteger('cost_price')->default(0);
            $t->decimal('margin_percent', 6, 2)->default(0);
            $t->boolean('is_active')->default(true);
            $t->integer('sort')->default(0);
            $t->timestamps();
            $t->index(['game_id', 'is_active', 'sort']);
        });

        Schema::create('banners', function (Blueprint $t) {
            $t->id();
            $t->string('title', 120);
            $t->string('image_path')->nullable();
            $t->string('link')->nullable();
            $t->integer('sort')->default(0);
            $t->boolean('is_active')->default(true);
            $t->timestamp('starts_at')->nullable();
            $t->timestamp('ends_at')->nullable();
            $t->timestamps();
        });

        Schema::create('promos', function (Blueprint $t) {
            $t->id();
            $t->string('code', 40)->unique();
            $t->string('title', 120);
            $t->string('discount_type', 10)->default('percent'); // percent | fixed
            $t->unsignedInteger('discount_value');
            $t->unsignedInteger('max_discount')->nullable();
            $t->unsignedInteger('min_purchase')->default(0);
            $t->unsignedInteger('usage_limit')->nullable();
            $t->unsignedInteger('used_count')->default(0);
            $t->boolean('is_active')->default(true);
            $t->timestamp('starts_at')->nullable();
            $t->timestamp('ends_at')->nullable();
            $t->timestamps();
        });
    }

    public function down(): void
    {
        foreach (['promos', 'banners', 'products', 'games', 'categories'] as $t) {
            Schema::dropIfExists($t);
        }
    }
};
