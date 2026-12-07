<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Category;
use App\Models\Game;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class CatalogController extends Controller
{
    public function categories(): JsonResponse
    {
        $rows = Category::query()->orderBy('sort')
            ->withCount(['games' => fn ($q) => $q->where('is_active', true)])->get()
            ->map(fn ($c) => ['slug' => $c->slug, 'name' => $c->name, 'games_count' => $c->games_count])->values();

        return response()->json(['data' => $rows]);
    }

    public function games(Request $request): JsonResponse
    {
        $q = Game::with('category')->where('is_active', true);
        if ($c = $request->query('category')) {
            $q->whereHas('category', fn ($x) => $x->where('slug', $c));
        }
        if ($s = trim((string) $request->query('q', ''))) {
            $q->where('name', 'ilike', '%'.addcslashes($s, '%_\\').'%');
        }
        $p = $q->orderByDesc('popular')->orderBy('sort')->paginate(min(max((int) $request->query('per_page', 100), 1), 200));

        return response()->json([
            'data' => $p->getCollection()->map(fn ($g) => $this->gameArr($g))->values(),
            'meta' => ['page' => $p->currentPage(), 'per_page' => $p->perPage(), 'total' => $p->total(), 'last_page' => $p->lastPage()],
        ]);
    }

    public function show(string $slug): JsonResponse
    {
        $g = Game::with(['category', 'products' => fn ($q) => $q->where('is_active', true)->orderBy('sort')])
            ->where('slug', $slug)->where('is_active', true)->firstOrFail();

        // Sengaja TIDAK menampilkan cost_price, margin_percent, supplier_sku, import_key.
        return response()->json(['data' => $this->gameArr($g) + [
            'products' => $g->products->map(fn ($p) => [
                'sku' => $p->sku, 'name' => $p->name, 'kind' => $p->kind,
                'is_first_topup' => $p->is_first_topup, 'price' => $p->price,
            ])->values(),
        ]]);
    }

    private function gameArr(Game $g): array
    {
        return [
            'slug' => $g->slug, 'name' => $g->name,
            'category' => ['slug' => $g->category->slug, 'name' => $g->category->name],
            'description' => $g->description, 'id_label' => $g->id_label, 'id_regex' => $g->id_regex,
            'needs_server' => $g->needs_server, 'popular' => $g->popular, 'color' => $g->color,
            'image_path' => $g->image_path, 'hero_path' => $g->hero_path,
        ];
    }
}
