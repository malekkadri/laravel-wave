FROM php:8.4-fpm-bookworm

RUN apt-get update && apt-get install -y --no-install-recommends libonig-dev \
    && docker-php-ext-install mbstring \
    && rm -rf /var/lib/apt/lists/*

RUN pecl install redis-6.3.0 && docker-php-ext-enable redis

COPY wave-pool.conf /usr/local/etc/php-fpm.d/zz-wave-pool.conf

ARG WAVE_FPM_WORKERS=110
RUN test "$WAVE_FPM_WORKERS" -ge 2 && test "$WAVE_FPM_WORKERS" -le 1100 \
    && sed -i "s/^pm.max_children = .*/pm.max_children = $WAVE_FPM_WORKERS/" /usr/local/etc/php-fpm.d/zz-wave-pool.conf
