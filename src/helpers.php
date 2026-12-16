<?php

declare(strict_types=1);

namespace Qruto\Wave;

use Illuminate\Foundation\Application;

if (! function_exists('laravel11OrHigher')) {
    function laravel11OrHigher(): bool
    {
        return version_compare(Application::VERSION, '11.0.0', '>=');
    }
}
