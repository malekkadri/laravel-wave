<?php

declare(strict_types=1);

namespace Qruto\Wave;

use Closure;
use Illuminate\Http\Request;

interface ServerSentEventSubscriber
{
    /** @return void */
    public function start(Closure $onMessage, Request $request, string $socket);
}
