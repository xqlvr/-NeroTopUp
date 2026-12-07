<?php

namespace Tests\Feature;

use App\Models\Game;
use App\Models\Product;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Artisan;
use Tests\TestCase;

class CatalogImportTest extends TestCase
{
    use RefreshDatabase;

    private function import(array $opts = [], ?string $file = null): void
    {
        Artisan::call('catalog:import', ['--file' => $file ?? base_path('tests/Fixtures/catalog_small.json')] + $opts);
    }

    public function test_imports_games_products_and_stable_skus(): void
    {
        $this->import();
        $this->assertSame(2, Game::count());
        $this->assertSame(5, Product::count());
        $this->assertTrue(Product::where('sku', 'mobilelegends:starlight-member')->exists());
        $this->assertTrue((bool) Game::where('slug', 'mobilelegends')->value('is_active'));
        $this->assertFalse((bool) Game::where('slug', 'tinygame')->value('is_active'));
        $this->assertTrue((bool) Product::where('sku', 'mobilelegends:50-50-bonus-diamonds')->value('is_first_topup'));
        $p = Product::where('sku', 'mobilelegends:86-diamonds')->first();
        $this->assertSame(22000, $p->price);
        $this->assertSame(20561, $p->cost_price);
        $this->assertEquals(7.0, (float) $p->margin_percent);
        $this->assertNull($p->supplier_sku);
    }

    public function test_import_is_idempotent(): void
    {
        $this->import();
        $skus = Product::orderBy('id')->pluck('sku')->all();
        $this->import();
        $this->import(['--update-meta' => true]);
        $this->assertSame(2, Game::count());
        $this->assertSame($skus, Product::orderBy('id')->pluck('sku')->all());
    }

    public function test_import_never_rewrites_sku_or_business_fields(): void
    {
        $this->import();
        $p = Product::where('sku', 'mobilelegends:86-diamonds')->first();
        $p->update(['sku' => 'mobilelegends:custom', 'supplier_sku' => 'ML86', 'price' => 12345, 'cost_price' => 999, 'is_active' => false]);
        Game::where('slug', 'mobilelegends')->update(['is_active' => false, 'image_path' => 'cdn/x.webp', 'hero_path' => 'cdn/h.webp']);

        $this->import(['--update-meta' => true]);

        $p->refresh();
        $this->assertSame('mobilelegends:custom', $p->sku);
        $this->assertSame('ML86', $p->supplier_sku);
        $this->assertSame(12345, $p->price);
        $this->assertSame(999, $p->cost_price);
        $this->assertFalse($p->is_active);
        $g = Game::where('slug', 'mobilelegends')->first();
        $this->assertFalse($g->is_active);
        $this->assertSame('cdn/x.webp', $g->image_path);
        $this->assertSame('cdn/h.webp', $g->hero_path);
        $this->assertSame(5, Product::count());
    }

    public function test_real_catalog_imports_cleanly(): void
    {
        $file = base_path('../assets/catalog.json');
        if (! is_file($file)) {
            $this->markTestSkipped('assets/catalog.json tidak ada');
        }
        $this->import([], $file);
        $this->assertGreaterThanOrEqual(200, Game::count());
        $this->assertGreaterThanOrEqual(3000, Product::count());
        $this->assertSame(Product::count(), Product::distinct('sku')->count('sku'));
        $this->assertSame(count(config('catalog.active')), Game::where('is_active', true)->count());
        $before = Product::orderBy('id')->pluck('sku')->all();
        $this->import([], $file);
        $this->assertSame($before, Product::orderBy('id')->pluck('sku')->all());
    }

    private function variant(callable $fn): string
    {
        $d = json_decode(file_get_contents(base_path('tests/Fixtures/catalog_small.json')), true);
        $f = tempnam(sys_get_temp_dir(), 'cat');
        file_put_contents($f, json_encode($fn($d)));

        return $f;
    }

    public function test_products_missing_from_catalog_are_deactivated_not_deleted(): void
    {
        $this->import();
        $f = $this->variant(function ($d) {
            $d[0]['p'] = array_values(array_filter($d[0]['p'], fn ($r) => $r[0] !== '172 Diamonds'));

            return $d;
        });
        $this->import([], $f);

        $this->assertSame(5, Product::count());
        $this->assertFalse(Product::where('sku', 'mobilelegends:172-diamonds')->first()->is_active);
        $this->assertSame(4, Product::where('is_active', true)->count());

        // muncul lagi di katalog: TIDAK diaktifkan otomatis (keputusan admin)
        $this->import();
        $this->assertFalse(Product::where('sku', 'mobilelegends:172-diamonds')->first()->is_active);
    }

    public function test_removed_game_is_deactivated_with_its_products(): void
    {
        $this->import();
        Game::where('slug', 'tinygame')->update(['is_active' => true]);
        $f = $this->variant(fn ($d) => [$d[0]]);
        $this->import([], $f);

        $this->assertSame(2, Game::count());
        $this->assertFalse((bool) Game::where('slug', 'tinygame')->value('is_active'));
        $this->assertSame(5, Product::count());
        $this->assertSame(0, Product::whereHas('game', fn ($q) => $q->where('slug', 'tinygame'))->where('is_active', true)->count());
        $this->assertTrue((bool) Game::where('slug', 'mobilelegends')->value('is_active'));
    }
}
