<?php

namespace App\Mail;

use Illuminate\Bus\Queueable;
use Illuminate\Mail\Mailable;
use Illuminate\Mail\Mailables\Content;
use Illuminate\Mail\Mailables\Envelope;
use Illuminate\Queue\SerializesModels;

class OtpMail extends Mailable
{
    use Queueable, SerializesModels;

    public function __construct(public string $code, public int $ttlMinutes)
    {
    }

    public function envelope(): Envelope
    {
        // Kode TIDAK boleh ada di subjek (muncul di log, notifikasi, dan pratinjau).
        return new Envelope(subject: 'Kode masuk Nerofy');
    }

    public function content(): Content
    {
        return new Content(text: 'emails.otp');
    }
}
