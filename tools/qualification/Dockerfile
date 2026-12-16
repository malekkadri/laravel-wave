FROM php:8.4-fpm-bookworm

RUN apt-get update && apt-get install -y --no-install-recommends libonig-dev \
    && docker-php-ext-install mbstring \
    && rm -rf /var/lib/apt/lists/*

RUN pecl install redis-6.3.0 && docker-php-ext-enable redis

COPY wave-pool.conf /usr/local/etc/php-fpm.d/zz-wave-pool.conf
