<?php

namespace Tests\Feature;

use Tests\TestCase;

class HealthTest extends TestCase
{
    public function test_health_endpoint_returns_ok(): void
    {
        $this->getJson('/api/v1/health')->assertOk()->assertJson(['status' => 'ok']);
    }

    public function test_unknown_api_route_returns_json_error(): void
    {
        $this->getJson('/api/v1/nope')->assertStatus(404)->assertJsonPath('error.code', 'not_found');
    }
}
