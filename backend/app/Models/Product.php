<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * cost_price = ESTIMASI (lihat CatalogImporter) sampai sinkron supplier di Tahap 4.
 */
class Product extends Model
{
    public const KINDS = ['first_topup', 'pass', 'regular'];

    protected $guarded = [];
    protected $casts = [
        'is_first_topup' => 'boolean', 'is_active' => 'boolean',
        'price' => 'integer', 'cost_price' => 'integer', 'margin_percent' => 'decimal:2',
    ];

    public function game(): BelongsTo
    {
        return $this->belongsTo(Game::class);
    }
}
