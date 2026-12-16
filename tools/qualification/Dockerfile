FROM php:8.4-fpm-bookworm

RUN pecl install redis-6.3.0 && docker-php-ext-enable redis

COPY wave-pool.conf /usr/local/etc/php-fpm.d/zz-wave-pool.conf
