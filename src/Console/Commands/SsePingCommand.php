<?php

namespace Qruto\Wave\Console\Commands;

use Illuminate\Console\Command;
use Illuminate\Support\Sleep;
use Qruto\Wave\Events\SsePingEvent;

class SsePingCommand extends Command
{
    /** @var string */
    protected $signature = 'sse:ping {--interval= : interval in seconds}';

    /** @var string */
    protected $description = 'Ping server sent event connections';

    /** @return int */
    public function handle()
    {
        $interval = filter_var($this->option('interval') ?? 0, FILTER_VALIDATE_INT, ['options' => ['min_range' => 0]]);

        if ($interval === false) {
            $this->components->error('The ping interval must be a non-negative integer.');

            return self::INVALID;
        }

        do {
            event(new SsePingEvent);
            $this->components->twoColumnDetail('<fg=gray>'.now().'</> SSE Wave Connections', '<fg=green;options=bold>PINGED</>');

            if ($interval === 0) {
                return self::SUCCESS;
            }

            Sleep::sleep($interval);
        } while (true);
    }
}
