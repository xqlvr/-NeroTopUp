<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration {
    public function up(): void
    {
        Schema::create('otp_codes', function (Blueprint $t) {
            $t->id();
            $t->string('email', 190)->index();
            $t->char('code_hash', 64);
            $t->unsignedSmallInteger('attempts')->default(0);
            $t->timestamp('expires_at');
            $t->timestamp('consumed_at')->nullable();
            $t->string('ip', 45)->nullable();
            $t->timestamps();
        });

        Schema::create('refresh_tokens', function (Blueprint $t) {
            $t->id();
            $t->foreignId('user_id')->constrained()->cascadeOnDelete();
            $t->uuid('family_id')->index();
            $t->unsignedBigInteger('parent_id')->nullable();
            $t->char('token_hash', 64)->unique();
            $t->unsignedBigInteger('access_token_id')->nullable()->index();
            $t->timestamp('used_at')->nullable();
            $t->timestamp('revoked_at')->nullable();
            // Terenkripsi. Hanya untuk jendela toleransi refresh (beberapa detik); dikosongkan setelahnya / saat rantai dicabut.
            $t->text('rotated_payload')->nullable();
            $t->timestamp('expires_at');
            $t->string('ip', 45)->nullable();
            $t->string('user_agent', 250)->nullable();
            $t->timestamps();
        });

        Schema::create('audit_logs', function (Blueprint $t) {
            $t->id();
            $t->unsignedBigInteger('user_id')->nullable()->index();
            $t->string('action', 60)->index();
            $t->string('subject_type', 60)->nullable();
            $t->unsignedBigInteger('subject_id')->nullable();
            $t->string('ip', 45)->nullable();
            $t->json('meta')->nullable();
            $t->timestamp('created_at')->useCurrent();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('audit_logs');
        Schema::dropIfExists('refresh_tokens');
        Schema::dropIfExists('otp_codes');
    }
};
