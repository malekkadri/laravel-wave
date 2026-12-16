<?php

declare(strict_types=1);

namespace Qruto\Wave\Storage;

use Illuminate\Support\Collection;

interface BroadcastEventHistory
{
    /** @return Collection<int, BroadcastingEvent> */
    public function getEventsFrom(string $id): Collection;

    /** @return string Redis stream ID of the stored event. */
    public function pushEvent(BroadcastingEvent $event);

    /** Return the latest event time in Unix milliseconds, or zero for an empty history. */
    public function lastEventTimestamp(): int;
}
