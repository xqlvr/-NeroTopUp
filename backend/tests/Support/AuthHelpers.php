<?php

namespace Tests\Support;

use App\Mail\OtpMail;
use Illuminate\Support\Facades\Mail;

trait AuthHelpers
{
    protected function otpCode(string $email): string
    {
        $this->postJson('/api/v1/auth/otp/request', ['email' => $email])->assertStatus(202);
        $code = null;
        Mail::assertSent(OtpMail::class, function (OtpMail $m) use (&$code, $email) {
            if ($m->hasTo($email)) {
                $code = $m->code;
            }

            return true;
        });

        return $code;
    }

    /** @return array<string, string> pasangan token */
    protected function login(string $email = 'gamer@example.com', string $name = 'Gamer'): array
    {
        $code = $this->otpCode($email);

        return $this->postJson('/api/v1/auth/otp/verify', ['email' => $email, 'code' => $code, 'name' => $name])
            ->assertOk()->json('tokens');
    }

    protected function freshGuards(): void
    {
        $this->app['auth']->forgetGuards();
    }
}
