<?php

it('keeps the default stream route available on the application host', function () {
    expect(app('router')->getRoutes()->getByName('wave.connection')->getDomain())->toBeNull();
});

it('registers all Wave endpoints on a configured domain', function () {
    config(['wave.domain' => 'events.example.test']);
    require __DIR__.'/../../routes/routes.php';

    $routes = collect(app('router')->getRoutes()->getRoutesByMethod())
        ->flatMap(fn ($routes) => array_values($routes))
        ->filter(fn ($route) => $route->getDomain() === 'events.example.test');

    expect($routes->pluck('uri')->unique()->sort()->values()->all())
        ->toBe(['wave', 'wave/presence-channel-users', 'wave/whisper']);
});
