<?php

namespace Tests\Feature;

use App\Models\Product;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Artisan;
use Tests\TestCase;

class CatalogApiTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        Artisan::call('catalog:import', ['--file' => base_path('tests/Fixtures/catalog_small.json')]);
    }

    public function test_categories_count_only_active_games(): void
    {
        $d = collect($this->getJson('/api/v1/catalog/categories')->assertOk()->json('data'))->keyBy('slug');
        $this->assertSame(1, $d['moba']['games_count']);
        $this->assertSame(0, $d['kasual']['games_count']);
    }

    public function test_games_lists_only_active_and_filters(): void
    {
        $this->getJson('/api/v1/catalog/games')->assertOk()->assertJsonCount(1, 'data')->assertJsonPath('data.0.slug', 'mobilelegends');
        $this->getJson('/api/v1/catalog/games?q=mobile')->assertJsonCount(1, 'data');
        $this->getJson('/api/v1/catalog/games?q=zzz')->assertJsonCount(0, 'data');
        $this->getJson('/api/v1/catalog/games?category=moba')->assertJsonCount(1, 'data');
        $this->getJson('/api/v1/catalog/games?category=kasual')->assertJsonCount(0, 'data');
    }

    public function test_show_returns_products_without_internal_fields(): void
    {
        $res = $this->getJson('/api/v1/catalog/games/mobilelegends')->assertOk()
            ->assertJsonCount(4, 'data.products')
            ->assertJsonPath('data.products.0.sku', 'mobilelegends:50-50-bonus-diamonds')
            ->assertJsonPath('data.products.0.price', 14000)
            ->assertJsonPath('data.products.0.is_first_topup', true);
        foreach (['cost_price', 'margin_percent', 'supplier_sku', 'import_key'] as $k) {
            $res->assertJsonMissingPath("data.products.0.$k");
        }
    }

    public function test_inactive_products_are_hidden(): void
    {
        Product::where('sku', 'mobilelegends:86-diamonds')->update(['is_active' => false]);
        $this->getJson('/api/v1/catalog/games/mobilelegends')->assertJsonCount(3, 'data.products');
    }

    public function test_inactive_game_returns_404(): void
    {
        $this->getJson('/api/v1/catalog/games/tinygame')->assertStatus(404)->assertJsonPath('error.code', 'not_found');
    }

    public function test_etag_returns_304_when_unchanged(): void
    {
        $etag = $this->getJson('/api/v1/catalog/games')->assertOk()->headers->get('ETag');
        $this->assertNotNull($etag);
        $this->getJson('/api/v1/catalog/games', ['If-None-Match' => $etag])->assertStatus(304);
    }
}
