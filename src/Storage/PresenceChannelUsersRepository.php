<?php

declare(strict_types=1);

namespace Qruto\Wave\Storage;

use Illuminate\Contracts\Auth\Authenticatable;

interface PresenceChannelUsersRepository
{
    /** @param array<string, mixed> $userInfo */
    public function join(string $channel, Authenticatable $user, array $userInfo, string $connectionId): bool;

    public function leave(string $channel, Authenticatable $user, string $connectionId): bool;

    /** @return list<array<string, mixed>> */
    public function getUsers(string $channel);

    /** @return list<array{channel: string, user_info: array<string, mixed>}> */
    public function removeConnection(Authenticatable $user, string $connectionId): array;
}
