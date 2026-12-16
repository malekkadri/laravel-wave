<?php

use Illuminate\Broadcasting\PrivateChannel;
use Illuminate\Contracts\Broadcasting\ShouldBroadcastNow;
use Illuminate\Support\Facades\Broadcast;
use Qruto\Wave\Tests\Support\User;

it('checks channel policy against each receiving user during live delivery and replay', function () {
    $owner = $this->user;
    $other = User::factory()->create();

    Broadcast::channel('orders.{ownerId}', fn (User $user, $ownerId) => (string) $user->id === $ownerId);

    $ownerStream = waveConnection($owner);
    $otherStream = waveConnection($other);
    $cursor = $otherStream->lastEventId();

    event(new class($owner->id) implements ShouldBroadcastNow
    {
        public function __construct(private int $ownerId) {}

        public function broadcastOn(): PrivateChannel
        {
            return new PrivateChannel('orders.'.$this->ownerId);
        }

        public function broadcastAs(): string
        {
            return 'updated';
        }
    });

    $name = 'private-orders.'.$owner->id.'.updated';

    $ownerStream->assertEventReceived($name);
    $otherStream->assertEventNotReceived($name);
    waveConnection($owner, $cursor)->assertEventReceived($name);
    waveConnection($other, $cursor)->assertEventNotReceived($name);
});
