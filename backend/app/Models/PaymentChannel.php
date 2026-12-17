<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class PaymentChannel extends Model
{
    protected $guarded = [];
    protected $casts = ['fee_flat' => 'integer', 'fee_percent' => 'decimal:2', 'expiry_minutes' => 'integer', 'is_active' => 'boolean'];
}
