<?php

namespace App\Exceptions;

use Illuminate\Http\JsonResponse;
use RuntimeException;

/** Galat bisnis yang dikirim sebagai {"error":{"code","message"}} dengan status HTTP yang tepat. */
class ApiError extends RuntimeException
{
    public function __construct(public string $errorCode, string $message, public int $status = 422, public array $extra = [])
    {
        parent::__construct($message);
    }

    public function render(): JsonResponse
    {
        return response()->json(['error' => ['code' => $this->errorCode, 'message' => $this->getMessage()] + $this->extra], $this->status);
    }
}
