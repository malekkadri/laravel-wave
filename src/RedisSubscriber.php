<?php

namespace Qruto\Wave;

use Closure;
use Illuminate\Http\Request;
use Illuminate\Redis\Connections\PhpRedisConnection;
use Illuminate\Redis\Connections\PredisConnection;
use Illuminate\Support\Facades\Redis;
use Qruto\Wave\Events\SseConnectionClosedEvent;
use RuntimeException;

class RedisSubscriber implements ServerSentEventSubscriber
{
    /** @return void */
    public function start(Closure $onMessage, Request $request, string $socket)
    {
        $name = config('broadcasting.connections.redis.connection');
        /** @var PhpRedisConnection|PredisConnection $connection */
        $connection = Redis::connection("$name-subscription");

        $previousIgnoreAbort = ignore_user_abort(true);
        $disconnected = new RuntimeException('SSE client disconnected.');

        try {
            $connection->psubscribe('*', function (string $message, string $channel) use ($onMessage, $disconnected): void {
                $onMessage($message, $channel);

                if ($this->clientDisconnected()) {
                    throw $disconnected;
                }
            });
        } catch (RuntimeException $exception) {
            if ($exception !== $disconnected) {
                throw $exception;
            }
        } finally {
            try {
                if ($connection instanceof PhpRedisConnection) {
                    $connection->disconnect();
                } else {
                    $connection->command('disconnect');
                }
            } finally {
                ignore_user_abort((bool) $previousIgnoreAbort);
                event(new SseConnectionClosedEvent($request->user(), $socket));
            }
        }
    }

    protected function clientDisconnected(): bool
    {
        return connection_aborted() !== 0;
    }
}
