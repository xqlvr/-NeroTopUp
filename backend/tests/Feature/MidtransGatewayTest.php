<?php

namespace Tests\Feature;

use App\Contracts\PaymentGateway;
use App\Models\Payment;
use App\Services\Payments\MidtransGateway;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Mail;
use RuntimeException;
use Tests\Support\PaymentHelpers;
use Tests\TestCase;

class MidtransGatewayTest extends TestCase
{
    use PaymentHelpers, RefreshDatabase;

    private const KEY = 'SB-Mid-server-FAKE';
    private const SECRET = 'test-signature-secret';

    private function gw(?string $secret = self::SECRET): MidtransGateway
    {
        return new MidtransGateway(self::KEY, $secret);
    }

    private function body(array $over = []): string
    {
        return json_encode($over + ['order_id' => 'NRF-01HXYZ-1', 'transaction_id' => 'tx-1', 'transaction_status' => 'settlement',
            'fraud_status' => 'accept', 'status_code' => '200', 'gross_amount' => '23000.00', 'signature_key' => '67900001fc55ca2d1c1b9a77f6d714fa99dad2d103dd6e655af4f3ed6956f802ba55e04513f316e7b4246d639a35170ac11d58c466626233837ff4ec624121f9']);
    }

    public function test_only_sandbox_credentials_are_accepted(): void
    {
        foreach ([['Mid-server-PROD', 'https://api.sandbox.midtrans.com'], ['', 'https://api.sandbox.midtrans.com'], [self::KEY, 'https://api.midtrans.com']] as [$key, $url]) {
            try {
                new MidtransGateway($key, null, $url);
                $this->fail('seharusnya ditolak');
            } catch (RuntimeException) {
                $this->addToAssertionCount(1);
            }
        }
        config(['nerofy.live_payments' => true]);
        $this->expectException(RuntimeException::class);
        $this->gw();
    }

    public function test_signature_matches_an_independently_computed_vector_and_rejects_tampering(): void
    {
        $this->assertTrue($this->gw()->verifyWebhook($this->body(), []));
        $this->assertFalse($this->gw()->verifyWebhook($this->body(['gross_amount' => '1.00']), []));
        $this->assertFalse($this->gw()->verifyWebhook($this->body(['signature_key' => 'salah']), []));
        $this->assertFalse($this->gw()->verifyWebhook('bukan json', []));
        $this->assertFalse($this->gw()->verifyWebhook(json_encode(['order_id' => 'x']), []));
    }

    public function test_signature_secret_falls_back_to_server_key_when_unset(): void
    {
        $onServerKey = $this->body(['signature_key' => 'becdc9fe74e3ba10583f04ccaf8e01753106f54ad9680f129f6b483909fa7e4a192eeb261822693facd6372cd582a16337532bcf9f3a35c761e5f78735bbcd2b']);
        $this->assertTrue($this->gw(null)->verifyWebhook($onServerKey, []));
        $this->assertFalse($this->gw(self::SECRET)->verifyWebhook($onServerKey, []));
    }

    public function test_notification_status_mapping_and_amount(): void
    {
        $g = $this->gw();
        $n = $g->parseNotification($this->body());
        $this->assertSame(['paid', 23000, 'NRF-01HXYZ-1'], [$n['status'], $n['amount'], $n['order_ref']]);
        $this->assertSame($n['event_key'], $g->parseNotification($this->body())['event_key']); // stabil untuk kiriman ulang

        $cases = [['capture', 'accept', 'paid'], ['capture', 'challenge', 'pending'], ['pending', null, 'pending'], ['deny', null, 'failed'],
            ['failure', null, 'failed'], ['expire', null, 'expired'], ['cancel', null, 'cancelled'], ['refund', null, 'paid']];
        foreach ($cases as [$ts, $fraud, $expected]) {
            $this->assertSame($expected, MidtransGateway::mapStatus($ts, $fraud), $ts);
        }
        $this->expectException(\Throwable::class);
        $g->parseNotification('{}');
    }

    public function test_charge_payloads_and_responses_per_channel(): void
    {
        Http::fake([
            '*/v2/charge' => Http::sequence()
                ->push(['status_code' => '201', 'transaction_id' => 'tx-va', 'va_numbers' => [['bank' => 'bca', 'va_number' => '1234567890']], 'expiry_time' => '2030-01-01 10:00:00'], 200)
                ->push(['status_code' => '201', 'transaction_id' => 'tx-qr', 'qr_string' => '00020101QR'], 200)
                ->push(['status_code' => '201', 'transaction_id' => 'tx-gp', 'actions' => [['name' => 'deeplink-redirect', 'url' => 'gojek://pay'], ['name' => 'generate-qr-code', 'url' => 'https://qr.example/x']]], 200)
                ->push(['status_code' => '201', 'transaction_id' => 'tx-mn', 'bill_key' => '998877', 'biller_code' => '70012'], 200)
                ->push(['status_code' => '201', 'transaction_id' => 'tx-cs', 'payment_code' => 'ALF123', 'store' => 'alfamart'], 200)
                ->push(['status_code' => '400', 'status_message' => 'ditolak'], 200),
        ]);
        $g = $this->gw();
        $exp = now()->addMinutes(60);

        $va = $g->createCharge('NRF-1-1', 23000, 'bca_va', ['name' => 'Budi', 'email' => 'b@example.com'], $exp);
        $this->assertSame(['1234567890', 'BCA', 'tx-va'], [$va['va_number'], $va['bank'], $va['ref']]);
        $this->assertStringStartsWith('2030-01-01T10:00:00', $va['expires_at']);
        Http::assertSent(function ($r) {
            $d = $r->data();
            return $r->hasHeader('Authorization', 'Basic '.base64_encode(self::KEY.':'))
                && $d['payment_type'] === 'bank_transfer' && $d['bank_transfer']['bank'] === 'bca'
                && $d['transaction_details'] === ['order_id' => 'NRF-1-1', 'gross_amount' => 23000]
                && $d['custom_expiry']['unit'] === 'minute' && $d['custom_expiry']['expiry_duration'] >= 59
                && $d['customer_details']['email'] === 'b@example.com';
        });

        $this->assertSame('00020101QR', $g->createCharge('NRF-1-2', 23000, 'qris')['qr_string']);
        $gp = $g->createCharge('NRF-1-3', 23000, 'gopay');
        $this->assertSame(['gojek://pay', 'https://qr.example/x'], [$gp['deeplink'], $gp['pay_url']]);
        $mn = $g->createCharge('NRF-1-4', 23000, 'mandiri_va');
        $this->assertSame(['998877', 'MANDIRI (kode 70012)'], [$mn['va_number'], $mn['bank']]);
        $cs = $g->createCharge('NRF-1-5', 23000, 'alfamart');
        $this->assertSame(['ALF123', 'ALFAMART'], [$cs['va_number'], $cs['bank']]);

        $this->expectException(RuntimeException::class);
        $g->createCharge('NRF-1-6', 23000, 'qris');
    }

    public function test_unsupported_channel_and_missing_status_raise(): void
    {
        $this->expectException(RuntimeException::class);
        $this->gw()->createCharge('NRF-1-1', 1000, 'ovo');
    }

    public function test_status_lookup_maps_and_unknown_transactions_raise(): void
    {
        Http::fake(['*/NRF-1-1/status' => Http::response(['transaction_status' => 'expire'], 200), '*/NRF-2-1/status' => Http::response(['status_code' => '404'], 200)]);
        $this->assertSame('expired', $this->gw()->getStatus('NRF-1-1')['status']);
        $this->expectException(RuntimeException::class);
        $this->gw()->getStatus('NRF-2-1');
    }

    public function test_full_order_flow_through_the_midtrans_adapter_with_http_faked(): void
    {
        Mail::fake();
        $this->seedCatalog();
        $this->app->bind(PaymentGateway::class, fn () => new MidtransGateway(self::KEY, self::SECRET));
        Http::fake([
            '*/v2/charge' => Http::response(['status_code' => '201', 'transaction_id' => 'tx-1', 'qr_string' => '00020101QR', 'expiry_time' => now('Asia/Jakarta')->addHour()->format('Y-m-d H:i:s')], 200),
            '*/status' => Http::response(['status_code' => '200', 'transaction_status' => 'settlement', 'fraud_status' => 'accept'], 200),
        ]);

        [$t, $id] = $this->newOrder();
        $this->payWith($t, $id, 'qris')->assertOk()->assertJsonPath('data.payment.provider', 'midtrans')->assertJsonPath('data.payment.qr_string', '00020101QR');
        $p = Payment::firstOrFail();

        $send = function (string $sig) use ($p) {
            $gross = $p->amount.'.00';
            $body = json_encode(['order_id' => $p->gateway_order_id, 'transaction_id' => 'tx-1', 'transaction_status' => 'settlement', 'fraud_status' => 'accept',
                'status_code' => '200', 'gross_amount' => $gross, 'signature_key' => $sig === 'ok' ? hash('sha512', $p->gateway_order_id.'200'.$gross.self::SECRET) : $sig]);

            return $this->call('POST', '/api/v1/webhooks/midtrans', [], [], [], ['CONTENT_TYPE' => 'application/json'], $body);
        };

        $send('palsu')->assertStatus(401);
        $this->assertSame('pending', $this->order($id)->status);
        $send('ok')->assertOk()->assertJsonPath('outcome', 'paid');
        $this->assertSame('success', $this->order($id)->status); // paid -> processing -> success (supplier tiruan, antrean sync)
        $send('ok')->assertOk()->assertJsonPath('status', 'duplicate');
    }
}
