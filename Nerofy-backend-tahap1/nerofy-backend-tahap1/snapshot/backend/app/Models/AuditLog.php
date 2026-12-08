<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class AuditLog extends Model
{
    public $timestamps = false;
    protected $guarded = [];
    protected $casts = ['meta' => 'array', 'created_at' => 'datetime'];

    public static function record(string $action, ?int $userId = null, array $meta = [], ?string $ip = null): void
    {
        static::create([
            'action' => $action,
            'user_id' => $userId,
            'meta' => $meta ?: null,
            'ip' => $ip ?? request()->ip(),
            'created_at' => now(),
        ]);
    }
}
