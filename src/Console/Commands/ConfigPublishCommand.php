<?php

declare(strict_types=1);

namespace Qruto\Wave\Console\Commands;

use function realpath;

class ConfigPublishCommand extends \Illuminate\Foundation\Console\ConfigPublishCommand
{
    /**
     * Override the base broadcast configuration file.
     *
     * @return array<string, string|false>
     */
    protected function getBaseConfigurationFiles(): array
    {
        return [
            'broadcasting' => realpath(__DIR__.'/../../../config/broadcasting.php'),
        ] + parent::getBaseConfigurationFiles();
    }
}
