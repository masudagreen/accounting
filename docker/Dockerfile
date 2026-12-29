FROM php:8.6-apache

# Install system dependencies and PHP extensions
RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
        libpng-dev \
        libjpeg62-turbo-dev \
        libfreetype6-dev \
        libonig-dev \
        libxml2-dev \
        libicu-dev \
        libzip-dev \
        zip \
        unzip \
        git \
    ; \
    docker-php-ext-configure gd --with-freetype --with-jpeg; \
    docker-php-ext-install -j"$(nproc)" \
        mbstring \
        pdo_mysql \
        mysqli \
        gd \
        intl \
        zip \
        bcmath \
    ; \
    rm -rf /var/lib/apt/lists/*

# Install Composer
COPY --from=composer:latest /usr/bin/composer /usr/bin/composer

# Enable Apache modules for .htaccess support
RUN a2enmod rewrite headers expires

# Update Apache config to allow .htaccess overrides
COPY docker/apache/000-default.conf /etc/apache2/sites-available/000-default.conf
