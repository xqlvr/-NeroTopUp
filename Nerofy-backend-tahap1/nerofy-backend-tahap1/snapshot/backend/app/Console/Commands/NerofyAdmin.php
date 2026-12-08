<?php

namespace App\Console\Commands;

use App\Models\AuditLog;
use App\Models\User;
use Illuminate\Console\Command;

class NerofyAdmin extends Command
{
    protected $signature = 'nerofy:admin {email} {--name= : Nama (wajib untuk akun baru)} {--role=admin : admin|finance}';
    protected $description = 'Membuat atau menaikkan akun staf (login tetap lewat OTP email)';

    public function handle(): int
    {
        $email = strtolower(trim($this->argument('email')));
        $role = $this->option('role');
        if (! filter_var($email, FILTER_VALIDATE_EMAIL) || ! in_array($role, ['admin', 'finance'], true)) {
            $this->error('Email tidak valid atau role bukan admin/finance.');

            return self::FAILURE;
        }
        $user = User::where('email', $email)->first();
        if (! $user && blank($this->option('name'))) {
            $this->error('Akun baru: sertakan --name="Nama".');

            return self::FAILURE;
        }
        $user = $user ?: new User(['email' => $email, 'name' => trim($this->option('name'))]);
        $user->role = $role;
        $user->save();
        AuditLog::record('admin.grant_role', $user->id, ['role' => $role], '127.0.0.1');
        $this->info("Akun $email sekarang berperan $role.");

        return self::SUCCESS;
    }
}
