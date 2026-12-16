<?php

declare(strict_types=1);

use Illuminate\Contracts\Console\Kernel;
use Illuminate\Http\Request;
use Qruto\Wave\RedisSubscriber;

$appPath = $argv[1];
require $appPath.'/vendor/autoload.php';
$app = require $appPath.'/bootstrap/app.php';
$app->make(Kernel::class)->bootstrap();

if (! $app->environment('local', 'testing')) {
    throw new RuntimeException('The lifecycle probe requires the isolated qualification app.');
}

$expected = new LogicException('Lifecycle fixture callback failed.');
try {
    $app->make(RedisSubscriber::class)->start(
        static function () use ($expected): never {
            throw $expected;
        },
        Request::create('/wave'),
        'fixture.callback',
    );
} catch (LogicException $exception) {
    if ($exception !== $expected) {
        throw $exception;
    }

    exit(0);
}

throw new RuntimeException('The subscription did not propagate the callback failure.');
