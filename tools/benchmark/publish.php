<?php

declare(strict_types=1);

use Illuminate\Contracts\Broadcasting\Factory;
use Illuminate\Contracts\Console\Kernel;

[, $path, $run, $first, $count] = $argv;

require $path.'/vendor/autoload.php';
$app = require $path.'/bootstrap/app.php';
$app->make(Kernel::class)->bootstrap();

if (! $app->environment('local', 'testing')) {
    throw new RuntimeException('The benchmark publisher requires an isolated local or testing application.');
}

$broadcaster = $app->make(Factory::class)->connection('redis');

for ($i = 0; $i < (int) $count; $i++) {
    $broadcaster->broadcast(['wave-benchmark'], 'sample', [
        'run' => $run,
        'sequence' => (int) $first + $i,
        'sentAt' => (int) (microtime(true) * 1000),
        'socket' => null,
    ]);

    // Give a disconnected development worker a chance to observe a write.
    usleep(5_000);
}
