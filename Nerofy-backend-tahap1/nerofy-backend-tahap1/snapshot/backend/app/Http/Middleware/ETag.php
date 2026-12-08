<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class ETag
{
    public function handle(Request $request, Closure $next): Response
    {
        $response = $next($request);
        if (! $request->isMethod('GET') || $response->getStatusCode() !== 200) {
            return $response;
        }
        $etag = '"'.md5((string) $response->getContent()).'"';
        $response->headers->set('ETag', $etag);
        $response->headers->set('Cache-Control', 'public, max-age=60');

        $sent = array_map(fn ($v) => trim(str_replace('W/', '', $v)), explode(',', (string) $request->header('If-None-Match')));
        if (in_array($etag, $sent, true)) {
            $response->setNotModified();
        }

        return $response;
    }
}
