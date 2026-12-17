<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Order extends Model
{
    public const STATUSES = ['pending', 'paid', 'processing', 'success', 'failed', 'expired', 'refunded'];

    protected $guarded = [];
    protected $casts = [
        'price' => 'integer', 'admin_fee' => 'integer', 'total' => 'integer', 'needs_refund' => 'boolean',
        'expires_at' => 'datetime', 'paid_at' => 'datetime', 'completed_at' => 'datetime',
    ];

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function game(): BelongsTo
    {
        return $this->belongsTo(Game::class);
    }

    public function product(): BelongsTo
    {
        return $this->belongsTo(Product::class);
    }

    public function payments(): HasMany
    {
        return $this->hasMany(Payment::class);
    }

    public function events(): HasMany
    {
        return $this->hasMany(OrderEvent::class);
    }

    /** Pembayaran terakhir yang masih pending. */
    public function activePayment(): ?Payment
    {
        return $this->payments()->where('status', 'pending')->latest('id')->first();
    }
}
