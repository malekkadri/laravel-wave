<?php

declare(strict_types=1);

namespace Qruto\Wave\Http\Controllers;

use Illuminate\Http\Request;
use Illuminate\Routing\Controller;
use Qruto\Wave\Http\Middleware\PingConnections;
use Qruto\Wave\Sse\ServerSentEventStream;
use Qruto\Wave\Storage\BroadcastEventHistory;
use Symfony\Component\HttpFoundation\Response;

class WaveConnection extends Controller
{
    public function __construct(protected BroadcastEventHistory $eventHistory)
    {
        $this->middleware(PingConnections::class);
    }

    /** @return Response */
    public function __invoke(Request $request, ServerSentEventStream $responseFactory)
    {
        return $responseFactory->toResponse($request);
    }
}
