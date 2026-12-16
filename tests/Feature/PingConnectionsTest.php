<?php

use Illuminate\Support\Facades\Event;
use Qruto\Wave\Events\SsePingEvent;
use Qruto\Wave\Storage\BroadcastEventHistory;
use Qruto\Wave\Storage\BroadcastingEvent;

it('pings existing streams when the last activity is older than the configured interval', function () {
    config(['wave.ping.eager_env' => 'local', 'wave.ping.frequency' => 30]);
    Event::fake([SsePingEvent::class]);

    app(BroadcastEventHistory::class)->pushEvent(BroadcastingEvent::fake());

    $this->get(route('wave.connection'))->assertOk();
    Event::assertNotDispatched(SsePingEvent::class);

    $this->travel(31)->seconds();
    $this->get(route('wave.connection'))->assertOk();
    Event::assertDispatchedTimes(SsePingEvent::class, 1);
});
