<?php

namespace App\Models;

use Illuminate\Auth\Authenticatable;
use Illuminate\Contracts\Auth\Authenticatable as AuthenticatableContract;
use Illuminate\Database\Eloquent\Model;
use Laravel\Sanctum\HasApiTokens;

class User extends Model implements AuthenticatableContract
{
    use Authenticatable, HasApiTokens;

    public const ROLES = ['customer', 'admin', 'finance'];

    protected $fillable = ['name', 'email', 'role', 'last_login_at', 'email_verified_at'];

    protected $casts = ['email_verified_at' => 'datetime', 'last_login_at' => 'datetime'];

    public function isStaff(): bool
    {
        return in_array($this->role, ['admin', 'finance'], true);
    }
}
