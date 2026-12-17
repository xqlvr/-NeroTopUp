<?php

namespace Tests\Support;

use App\Models\Category;
use App\Models\Game;
use App\Models\Order;
use App\Models\Product;
use App\Models\User;
use Illuminate\Support\Str;

trait MakesOrders
{
    protected function makeUser(string $email = 'buyer@example.com'): User
    {
        return User::firstOrCreate(['email' => $email], ['name' => 'Pembeli', 'role' => 'customer']);
    }

    protected function makeProduct(array $over = []): Product
    {
        $cat = Category::firstOrCreate(['slug' => 'moba'], ['name' => 'MOBA']);
        $game = Game::firstOrCreate(['slug' => 'mobilelegends'], [
            'category_id' => $cat->id, 'name' => 'Mobile Legends', 'is_active' => true, 'needs_server' => true,
            'id_label' => 'User ID', 'id_regex' => '^\d{6,12}$',
        ]);

        return Product::create($over + [
            'game_id' => $game->id, 'sku' => 'mobilelegends:'.Str::random(8), 'import_key' => Str::random(20), 'name' => '86 Diamonds',
            'kind' => 'regular', 'price' => 22000, 'cost_price' => 20561, 'margin_percent' => 7,
        ]);
    }

    protected function makeOrder(array $over = []): Order
    {
        $user = $over['user'] ?? $this->makeUser();
        unset($over['user']);
        $p = $over['product'] ?? $this->makeProduct();
        unset($over['product']);

        return Order::create($over + [
            'public_id' => 'NRF-'.Str::upper((string) Str::ulid()), 'user_id' => $user->id, 'game_id' => $p->game_id, 'product_id' => $p->id,
            'game_slug' => 'mobilelegends', 'game_name' => 'Mobile Legends', 'sku' => $p->sku, 'product_name' => $p->name,
            'target_user_id' => '123456789', 'target_server_id' => '1234', 'price' => $p->price, 'admin_fee' => 0, 'total' => $p->price,
            'status' => 'pending', 'idempotency_key' => Str::random(16), 'request_hash' => str_repeat('a', 64),
            'expires_at' => now()->addHour(),
        ]);
    }
}
