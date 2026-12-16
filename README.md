# Laravel Wave

Broadcast Laravel events to browsers over Server-Sent Events (SSE). Wave uses Laravel’s Redis broadcaster, Laravel channel policies, and a Redis Stream for short reconnect replay. This is an independent community fork of [Slava Razum’s Laravel Wave](https://github.com/qruto/laravel-wave).

- Public, private and presence channels through Laravel Echo
- One stream per Echo connector, with browser-side event dispatch
- Redis-backed replay and configurable pings

## Compatibility and installation

The fork is in pre-release development. Composer targets Laravel 12 and 13 on PHP 8.3–8.5, with legacy Laravel 10 and 11 constraints retained. The [compatibility record](docs/compatibility.md) lists the exact versions exercised.

Use the [pre-release Composer procedure](docs/migration.md) to install from the fork or a local checkout. The original `qruto/laravel-wave` distribution and the upstream npm package are maintained separately.

## Quick start

Configure the Redis connection in `config/database.php`, enable the Redis broadcaster, and run a queue worker for queued broadcasts.

~~~dotenv
BROADCAST_CONNECTION=redis
REDIS_CLIENT=phpredis
~~~

For Laravel 10 applications that read `BROADCAST_DRIVER`, set that variable instead. Verify the active setting with `php artisan config:show broadcasting`. Laravel 11 and later can run `php artisan install:broadcasting`. For a manual setup on Laravel 11 or newer, run `php artisan config:publish broadcasting` and ensure the published configuration includes the Redis connection. On Laravel 10, configure the Redis broadcaster in `config/broadcasting.php`. Then install the upstream connector and its Echo peer and add the following to your application entry point.

~~~sh
npm install --save-dev 'laravel-echo@^1.15.3' 'laravel-wave@^0.8.1'
~~~

~~~js
import Echo from 'laravel-echo';
import { WaveConnector } from 'laravel-wave';

export const echo = new Echo({ broadcaster: WaveConnector });
echo.channel('dashboard').listen('.dashboard.updated', (event) => {
    console.log(event.status);
});
~~~

Publish a development event in `php artisan tinker` with the Redis broadcaster selected.

~~~php
app(\Illuminate\Contracts\Broadcasting\Factory::class)
    ->connection('redis')
    ->broadcast(['dashboard'], 'dashboard.updated', ['status' => 'ready', 'socket' => null]);
~~~

When building application events, use Laravel’s `ShouldBroadcast` or `ShouldBroadcastNow` and return a `Channel`, `PrivateChannel` or `PresenceChannel` from `broadcastOn()`. The test suite exercises Laravel events and their channel names.

### Private and presence channels

Register authorization callbacks in `routes/channels.php` and enable Laravel’s broadcasting route registration. Keep the browser and stream same-origin for the standard session and CSRF configuration.

~~~php
use Illuminate\Support\Facades\Broadcast;

Broadcast::channel('users.{id}', fn ($user, $id) => (string) $user->getAuthIdentifier() === $id);

Broadcast::channel('team.{id}', function ($user, $id) {
    return (string) $user->team_id === $id
        ? ['id' => $user->getAuthIdentifier(), 'name' => $user->name]
        : false;
});
~~~

Use `echo.private('users.42')` for a server event on `new PrivateChannel('users.42')`. Use `echo.join('team.7')` for a presence channel. Adjust the team policy to match your application’s membership model. The Echo connector uses Laravel’s auth endpoint for private channels and Wave’s presence routes for membership operations.

### Configuration

Publish defaults with `php artisan vendor:publish --tag=wave-config`. The stream endpoint defaults to `GET /wave`. `wave.path` changes its prefix and `wave.domain` can scope every Wave endpoint to a host. `wave.middleware` defaults to `web`. `wave.auth_middleware` and `wave.guard` control presence and whisper routes. `wave.resume_lifetime` defaults to 60 seconds, `wave.retry` controls the SSE retry field in milliseconds, and `wave.ping` configures connection-triggered pings. Rebuild the route and config caches after changing these values.

## Deploying and troubleshooting

Reserve capacity for long-lived requests and Redis subscriptions. Use `php artisan sse:ping --interval=30` under a supervisor when you need independent periodic pings. Configure proxy buffering and timeouts for SSE and size the worker pool for both open streams and ordinary requests.

- [Deployment, scaling and troubleshooting](docs/deployment.md)
- [SSE benchmark and local smoke result](docs/benchmark.md)
- [Laravel, Vue, React, dashboards and notifications](docs/integrations.md)
- [Migration and rollback](docs/migration.md)
- [Verification and release checklist](docs/release.md)

See [CONTRIBUTING.md](CONTRIBUTING.md) for development and [SECURITY.md](SECURITY.md) for private vulnerability reporting.

## Credits and license

Created by [Slava Razum](https://github.com/slavarazum) and the [upstream contributors](https://github.com/qruto/laravel-wave/graphs/contributors). Fork maintained by [Malek Kadri](https://github.com/malekkadri) and [contributors](https://github.com/malekkadri/laravel-wave/graphs/contributors). The original project used the [Spatie package skeleton](https://github.com/spatie/package-skeleton-laravel). Licensed under the [MIT License](LICENSE.md).
