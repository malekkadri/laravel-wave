<?php

use Qruto\Wave\WaveServiceProvider;

it('keeps subscription reads bounded for URL and custom Redis options', function () {
    config([
        'wave.subscription_idle_timeout' => 45,
        'database.redis.default' => [
            'url' => 'rediss://localhost:6380/5?persistent=true&read_timeout=0',
            'options' => ['persistent' => true, 'read_timeout' => 0],
        ],
    ]);

    (new WaveServiceProvider($this->app))->registeringPackage();

    $subscription = config('database.redis.default-subscription');
    expect($subscription)->not->toHaveKey('url')
        ->and($subscription['driver'])->toBe('tls')
        ->and($subscription['port'])->toBe(6380)
        ->and($subscription['persistent'])->toBeFalse()
        ->and($subscription['read_timeout'])->toBe(45)
        ->and($subscription['read_write_timeout'])->toBe(45)
        ->and($subscription['options']['persistent'])->toBeFalse()
        ->and($subscription['options']['read_timeout'])->toBe(45)
        ->and(config('database.redis.default.options.persistent'))->toBeTrue();
});
