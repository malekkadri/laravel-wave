# Draft upstream announcement

Thanks to Slava and everyone who built and contributed to Laravel Wave. I saw the maintainer note and started an independent community fork to keep the Laravel broadcasting integration usable on current Laravel and PHP versions.

The draft branch incorporates Balazs Sebesteny’s Laravel 13 work and hello-liang-shan’s optional route domain. It also defers Redis initialization so resolving Wave controllers works before Redis is available, fixes portable SSE framing, and tests the published connector with its Echo 1.x peer. The PHP suite passes on Laravel 12 and 13 with PHP 8.3, 8.4 and 8.5 in both latest and lowest dependency runs. The release remains in preparation, with the validation record and outstanding work documented in the fork.

The code and draft work are at [malekkadri/laravel-wave](https://github.com/malekkadri/laravel-wave/tree/feat/community-maintenance). Feedback, test cases from existing installations, and contributions are welcome. I would be glad to coordinate changes with the upstream maintainers and discuss the fork becoming an official successor if that works for the project.
