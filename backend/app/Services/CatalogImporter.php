<?php

namespace App\Services;

use App\Models\Category;
use App\Models\Game;
use App\Models\Product;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

/**
 * Impor idempoten dari assets/catalog.json.
 * ATURAN: SKU, supplier_sku, harga, cost_price, margin, status aktif, dan path gambar tidak pernah
 * ditulis ulang pada baris yang sudah ada. Produk dicocokkan lewat import_key (game|kind|label),
 * bukan urutan indeks.
 *
 * Produk (dan game) yang tidak ada lagi di catalog.json DINONAKTIFKAN, tidak dihapus (riwayat order tetap
 * valid) dan tidak diaktifkan kembali otomatis bila muncul lagi: itu keputusan admin.
 *
 * cost_price hasil impor hanyalah ESTIMASI (harga jual / (1 + margin)), bukan harga modal sebenarnya.
 * Jangan dipakai untuk laporan laba sebelum sinkron supplier (Tahap 4).
 */
class CatalogImporter
{
    private const KINDS = ['first_topup', 'pass', 'regular'];

    public function import(array $games, bool $updateMeta = false): array
    {
        $stats = ['games_new' => 0, 'games_meta_updated' => 0, 'products_new' => 0, 'products_deactivated' => 0, 'games_deactivated' => 0];
        $active = (array) config('catalog.active', []);
        $margin = (float) config('catalog.default_margin_percent', 7.0);

        $seen = [];
        $slugs = [];
        DB::transaction(function () use ($games, $updateMeta, $active, $margin, &$stats, &$seen, &$slugs) {
            foreach ($games as $i => $j) {
                $cat = Category::firstOrCreate(
                    ['slug' => Str::slug($j['cat'])],
                    ['name' => $j['cat'], 'sort' => Category::count()]
                );
                $meta = [
                    'name' => $j['name'], 'description' => $j['d'], 'id_label' => $j['idl'], 'id_regex' => $j['idr'],
                    'needs_server' => (bool) $j['srv'], 'popular' => (bool) $j['pop'],
                    'color' => sprintf('#%06X', $j['c'] & 0xFFFFFF),
                ];
                $game = Game::where('slug', $j['id'])->first();
                if (! $game) {
                    $game = Game::create($meta + [
                        'slug' => $j['id'], 'category_id' => $cat->id, 'sort' => $i,
                        'is_active' => in_array($j['id'], $active, true),
                        'image_path' => "assets/games/{$j['id']}.png",
                    ]);
                    $stats['games_new']++;
                } elseif ($updateMeta) {
                    $game->update($meta + ['category_id' => $cat->id]);
                    $stats['games_meta_updated']++;
                }
                $slugs[] = $j['id'];
                $stats['products_new'] += $this->products($game, $j['p'], $margin, $seen);
            }

            // Yang hilang dari katalog dinonaktifkan (bukan dihapus).
            $gone = Product::where('is_active', true)->pluck('import_key', 'id')->reject(fn ($k) => isset($seen[$k]))->keys();
            foreach ($gone->chunk(1000) as $ids) {
                Product::whereIn('id', $ids->all())->update(['is_active' => false]);
            }
            $stats['products_deactivated'] = $gone->count();
            $stats['games_deactivated'] = Game::where('is_active', true)->whereNotIn('slug', $slugs)->update(['is_active' => false]);
        });

        return $stats;
    }

    private function products(Game $game, array $rows, float $margin, array &$seen): int
    {
        $existing = Product::where('game_id', $game->id)->pluck('sku', 'import_key');
        $taken = array_flip($existing->values()->all());
        $now = now();
        $new = [];

        foreach ($rows as $idx => [$label, $price, $g]) {
            $kind = self::KINDS[$g];
            $key = "{$game->slug}|$kind|$label";
            $seen[$key] = true;
            if ($existing->has($key)) {
                continue;
            }
            $base = $game->slug.':'.(Str::slug($label) ?: 'item');
            $sku = $base;
            for ($n = 2; isset($taken[$sku]); $n++) {
                $sku = $base.'-'.$n;
            }
            $taken[$sku] = true;
            // cost_price = ESTIMASI (lihat docblock kelas), bukan harga modal supplier.
            $new[] = [
                'game_id' => $game->id, 'sku' => $sku, 'supplier_sku' => null, 'import_key' => $key,
                'legacy_id' => "{$game->slug}-$idx", 'name' => $label, 'kind' => $kind,
                'is_first_topup' => $g === 0, 'price' => $price,
                'cost_price' => (int) round($price / (1 + $margin / 100)), 'margin_percent' => $margin,
                'is_active' => true, 'sort' => $idx, 'created_at' => $now, 'updated_at' => $now,
            ];
        }
        foreach (array_chunk($new, 500) as $chunk) {
            Product::insert($chunk);
        }

        return count($new);
    }
}
