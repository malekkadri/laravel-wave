<?php

namespace Qruto\Wave;

use Closure;
use Illuminate\Http\Request;
use Illuminate\Redis\Connections\PhpRedisConnection;
use Illuminate\Redis\Connections\PredisConnection;
use Illuminate\Support\Facades\Redis;
use Qruto\Wave\Events\SseConnectionClosedEvent;
use RuntimeException;
use Throwable;

class RedisSubscriber implements ServerSentEventSubscriber
{
    /** @return void */
    public function start(Closure $onMessage, Request $request, string $socket)
    {
        $name = config('broadcasting.connections.redis.connection');
        /** @var PhpRedisConnection|PredisConnection $connection */
        $connection = Redis::connection("$name-subscription");
        $pattern = '*';
        $previousIgnoreAbort = ignore_user_abort(true);
        $stopped = new RuntimeException('SSE client disconnected.');
        $failure = null;

        try {
            $connection->psubscribe($pattern, function (string $message, string $channel) use ($onMessage, $connection, $pattern, $stopped, &$failure): void {
                try {
                    $onMessage($message, $channel);
                    if (! $this->clientDisconnected()) {
                        return;
                    }
                } catch (Throwable $exception) {
                    $failure = $exception;
                }

                if ($connection instanceof PhpRedisConnection) {
                    // PhpRedis 6.3 keeps reading after a PHP callback throws.
                    $connection->client()->punsubscribe([$pattern]);

                    return;
                }

                throw $failure ?? $stopped;
            });

            if ($failure instanceof Throwable) {
                throw $failure;
            }
        } catch (RuntimeException $exception) {
            if ($exception !== $stopped) {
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
