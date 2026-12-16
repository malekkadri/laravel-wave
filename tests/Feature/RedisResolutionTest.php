<?php

use Illuminate\Support\Facades\Redis;
use Qruto\Wave\Http\Controllers\PresenceChannelUsersController;
use Qruto\Wave\Http\Controllers\WaveConnection;
use Qruto\Wave\Storage\BroadcastEventHistory;
use Qruto\Wave\Storage\PresenceChannelUsersRepository;

it('resolves Wave services and controllers without connecting to Redis', function () {
    Redis::shouldReceive('connection')->never();

    expect(app(WaveConnection::class))->toBeInstanceOf(WaveConnection::class)
        ->and(app(PresenceChannelUsersController::class))->toBeInstanceOf(PresenceChannelUsersController::class)
        ->and(app(BroadcastEventHistory::class))->toBeInstanceOf(BroadcastEventHistory::class)
        ->and(app(PresenceChannelUsersRepository::class))->toBeInstanceOf(PresenceChannelUsersRepository::class);
});

it('propagates Redis connection failures when storage is used', function () {
    Redis::shouldReceive('connection')->twice()->andThrow(new RuntimeException('Redis is unavailable'));

    $history = app(BroadcastEventHistory::class);
    $presence = app(PresenceChannelUsersRepository::class);

    expect(fn () => $history->lastEventTimestamp())->toThrow(RuntimeException::class, 'Redis is unavailable')
        ->and(fn () => $presence->getUsers('presence-test'))->toThrow(RuntimeException::class, 'Redis is unavailable');
});
