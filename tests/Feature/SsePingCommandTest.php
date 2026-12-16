<?php

use Illuminate\Support\Facades\Event;
use Qruto\Wave\Events\SsePingEvent;

it('publishes one heartbeat by default', function () {
    Event::fake([SsePingEvent::class]);

    $this->artisan('sse:ping')->expectsOutputToContain('PINGED')->assertSuccessful();

    Event::assertDispatchedTimes(SsePingEvent::class, 1);
});

it('rejects invalid heartbeat intervals without dispatching an event', function (string $interval) {
    Event::fake([SsePingEvent::class]);

    $this->artisan('sse:ping', ['--interval' => $interval])
        ->expectsOutputToContain('non-negative integer')
        ->assertExitCode(2);

    Event::assertNotDispatched(SsePingEvent::class);
})->with(['-1', 'fast', '1.5']);
