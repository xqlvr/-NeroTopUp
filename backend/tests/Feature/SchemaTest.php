<?php

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Game;
use App\Models\Product;
use Illuminate\Database\QueryException;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Schema;
use Tests\TestCase;

class SchemaTest extends TestCase
{
    use RefreshDatabase;

    public function test_expected_tables_and_columns_exist(): void
    {
        foreach (['users', 'otp_codes', 'refresh_tokens', 'audit_logs', 'personal_access_tokens', 'categories', 'games', 'products', 'banners', 'promos'] as $t) {
            $this->assertTrue(Schema::hasTable($t), "tabel $t");
        }
        $this->assertTrue(Schema::hasColumns('products', ['sku', 'supplier_sku', 'cost_price', 'margin_percent', 'import_key', 'price']));
        $this->assertTrue(Schema::hasColumns('games', ['image_path', 'hero_path', 'is_active']));
    }

    private function product(string $sku, ?string $supplier): Product
    {
        $cat = Category::firstOrCreate(['slug' => 'x'], ['name' => 'X']);
        $game = Game::firstOrCreate(['slug' => 'g'], ['name' => 'G', 'category_id' => $cat->id]);

        return Product::create(['game_id' => $game->id, 'sku' => $sku, 'supplier_sku' => $supplier,
            'import_key' => 'k-'.$sku, 'name' => $sku, 'kind' => 'regular', 'price' => 1000]);
    }

    public function test_supplier_sku_is_nullable_but_unique_when_set(): void
    {
        $this->product('g:a', null);
        $this->product('g:b', null);
        $this->product('g:c', 'SUP-1');
        $this->expectException(QueryException::class);
        $this->product('g:d', 'SUP-1');
    }

    public function test_sku_is_unique(): void
    {
        $this->product('g:a', null);
        $this->expectException(QueryException::class);
        $this->product('g:a', null);
    }
}
