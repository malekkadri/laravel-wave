<?php

use Illuminate\Http\Request;
use Illuminate\Redis\Connections\PhpRedisConnection;
use Illuminate\Support\Facades\Event;
use Illuminate\Support\Facades\Redis;
use Qruto\Wave\Events\SseConnectionClosedEvent;
use Qruto\Wave\RedisSubscriber;

it('releases Redis and reports when a subscriber detects a disconnected client', function () {
    Event::fake([SseConnectionClosedEvent::class]);
    $request = Request::create('/wave');
    $request->setUserResolver(fn () => $this->user);
    $connection = Mockery::mock(PhpRedisConnection::class);
    $unsubscribed = false;
    $client = Mockery::mock(\Redis::class);
    $client->expects('punsubscribe')->with(['*'])->andReturnUsing(function () use (&$unsubscribed) {
        $unsubscribed = true;

        return ['*' => true];
    });
    $connection->expects('client')->andReturn($client);
    $connection->expects('psubscribe')->andReturnUsing(function ($pattern, $deliver) use (&$unsubscribed) {
        expect($pattern)->toBe('*');
        $deliver('first', 'channel');
        if (! $unsubscribed) {
            $deliver('second', 'channel');
        }
    });
    $connection->expects('disconnect');
    Redis::expects('connection')->with('default-subscription')->andReturn($connection);

    $messages = [];
    $subscriber = new class extends RedisSubscriber
    {
        protected function clientDisconnected(): bool
        {
            return true;
        }
    };

    $subscriber->start(function ($message, $channel) use (&$messages) {
        $messages[] = [$message, $channel];
    }, $request, '1.2');

    expect($messages)->toBe([['first', 'channel']]);
    Event::assertDispatchedTimes(SseConnectionClosedEvent::class, 1);
    Event::assertDispatched(SseConnectionClosedEvent::class, fn ($event) => $event->user === $this->user && $event->connectionId === '1.2');
});

it('disconnects when Redis terminates the subscription and preserves the failure', function () {
    Event::fake([SseConnectionClosedEvent::class]);
    $connection = Mockery::mock(PhpRedisConnection::class);
    $connection->expects('psubscribe')->andThrow(new RedisException('Redis went away.'));
    $connection->expects('disconnect');
    Redis::expects('connection')->with('default-subscription')->andReturn($connection);

    expect(fn () => (new RedisSubscriber)->start(fn () => null, Request::create('/wave'), '2.3'))
        ->toThrow(RedisException::class, 'Redis went away.');

    Event::assertDispatchedTimes(SseConnectionClosedEvent::class, 1);
});

it('leaves the request settings alone when Redis cannot establish the subscription', function () {
    Event::fake([SseConnectionClosedEvent::class]);
    Redis::expects('connection')->with('default-subscription')->andThrow(new RedisException('Cannot connect.'));
    $initial = ignore_user_abort();

    expect(fn () => (new RedisSubscriber)->start(fn () => null, Request::create('/wave'), '3.4'))
        ->toThrow(RedisException::class, 'Cannot connect.')
        ->and(ignore_user_abort())->toBe($initial);

    Event::assertNotDispatched(SseConnectionClosedEvent::class);
});
