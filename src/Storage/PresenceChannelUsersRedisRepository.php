<?php

namespace Qruto\Wave\Storage;

use Illuminate\Contracts\Auth\Authenticatable;
use Illuminate\Redis\Connections\Connection;
use Illuminate\Redis\Connections\PhpRedisConnection;
use Illuminate\Support\Facades\Redis;
use Qruto\Wave\BroadcastingUserIdentifier;

class PresenceChannelUsersRedisRepository implements PresenceChannelUsersRepository
{
    use BroadcastingUserIdentifier;

    /** @var Connection|null */
    private $db;

    /** @return Connection */
    private function connection()
    {
        return $this->db ??= Redis::connection(config('broadcasting.connections.redis.connection'));
    }

    protected function channelMemberKey(string $channel, string ...$suffixes): string
    {
        return implode(':', \array_merge(['broadcasting_channels', $channel], $suffixes));
    }

    protected function userChannelsKey(Authenticatable $user): string
    {
        return implode(':', ['broadcasting_channels', $this->userKey($user), 'user_channels']);
    }

    /** @param array<string, mixed> $value */
    protected function serialize(array $value): string
    {
        return json_encode($value, JSON_THROW_ON_ERROR);
    }

    /** @return array<string, mixed> */
    private function unserialize(string $value): array
    {
        $data = json_decode($value, true, 512, JSON_THROW_ON_ERROR);

        if (! is_array($data)) {
            throw new \UnexpectedValueException('Redis presence metadata must be an array.');
        }

        return $data;
    }

    /** @param array<string, mixed> $userInfo */
    public function join(string $channel, Authenticatable $user, array $userInfo, string $connectionId): bool
    {
        $userKey = $this->userKey($user);
        $usersHashKey = $this->channelMemberKey($channel, 'users');
        $socketsSetKey = $this->channelMemberKey($channel, $userKey, 'user_sockets');
        $userChannelsKey = $this->userChannelsKey($user);

        $luaScript = <<<'LUA'
            local firstJoin = redis.call('hexists', KEYS[1], ARGV[1]) == 0
            redis.call('sadd', KEYS[2], ARGV[3])
            redis.call('hset', KEYS[1], ARGV[1], ARGV[2])
            redis.call('sadd', KEYS[3], ARGV[4])
            return firstJoin and 1 or 0
        LUA;

        return $this->evaluate(
            $luaScript,
            3,
            $usersHashKey, $socketsSetKey, $userChannelsKey,
            $userKey, $this->serialize($userInfo), $connectionId, $channel
        );
    }

    public function leave(string $channel, Authenticatable $user, string $connectionId): bool
    {
        $userKey = $this->userKey($user);
        $socketsSetKey = $this->channelMemberKey($channel, $userKey, 'user_sockets');
        $usersHashKey = $this->channelMemberKey($channel, 'users');
        $userChannelsKey = $this->userChannelsKey($user);

        $luaScript = <<<'LUA'
            if redis.call('sismember', KEYS[1], ARGV[1]) == 1 then
                redis.call('srem', KEYS[1], ARGV[1])
                if redis.call('scard', KEYS[1]) == 0 then
                    redis.call('srem', KEYS[3], ARGV[3])
                    redis.call('hdel', KEYS[2], ARGV[2])
                    return 1
                end
            end
            return 0
        LUA;

        return $this->evaluate(
            $luaScript,
            3,
            $socketsSetKey, $usersHashKey, $userChannelsKey,
            $connectionId, $userKey, $channel
        );
    }

    /** @return list<array<string, mixed>> */
    public function getUsers(string $channel): array
    {
        $members = $this->connection()->hgetall($this->channelMemberKey($channel, 'users'));
        $users = [];
        foreach ($members ?: [] as $value) {
            $users[] = $this->unserialize($value);
        }

        return $users;
    }

    private function evaluate(string $script, int $keyCount, string ...$arguments): bool
    {
        $connection = $this->connection();

        if ($connection instanceof PhpRedisConnection) {
            return (bool) $connection->eval($script, $keyCount, ...$arguments);
        }

        return (bool) $connection->command('eval', [$script, $keyCount, ...$arguments]);
    }

    /** @return list<array{channel: string, user_info: array<string, mixed>}> */
    public function removeConnection(Authenticatable $user, string $connectionId): array
    {
        $removed = [];
        $channels = $this->connection()->smembers($this->userChannelsKey($user));
        foreach ($channels ?: [] as $channel) {
            $channel = (string) $channel;
            $value = $this->connection()->hget($this->channelMemberKey($channel, 'users'), $this->userKey($user));
            if (! is_string($value) || ! $this->leave($channel, $user, $connectionId)) {
                continue;
            }

            $removed[] = ['channel' => $channel, 'user_info' => $this->unserialize($value)];
        }

        return $removed;
    }
}
