<?php

declare(strict_types=1);

namespace Qruto\Wave;

use Illuminate\Contracts\Auth\Authenticatable;
use Qruto\Wave\Storage\BroadcastingEvent;

class PresenceChannelEventHandler implements PresenceChannelEvent
{
    use BroadcastingUserIdentifier;

    public function isLeaveEvent(BroadcastingEvent $event, Authenticatable $user): bool
    {
        return $event->name === 'leave' && $this->fromPresenceChannel($event);
    }

    public function isSelfLeaveEvent(BroadcastingEvent $event, Authenticatable $user): bool
    {
        if (! $this->isLeaveEvent($event, $user) || ! is_array($event->data)) {
            return false;
        }

        $eventUser = $event->data['userId'] ?? null;

        return (is_string($eventUser) || is_int($eventUser)) && (string) $eventUser === $this->userKey($user);
    }

    public function fromPresenceChannel(BroadcastingEvent $event): bool
    {
        return str_starts_with($event->channel, 'presence-');
    }

    /** @return void */
    public function formatLeaveEventForSending(BroadcastingEvent $event)
    {
        if (is_array($event->data) && is_array($event->data['userInfo'] ?? null)) {
            $event->data = $event->data['userInfo'];
        }
    }
}
