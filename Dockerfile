FROM php:8.3-apache

# PDO MySQL powers the application database connection. The MySQL client is
# included for the one-time schema import task described in the deployment guide.
RUN apt-get update \
    && apt-get install -y --no-install-recommends default-mysql-client libonig-dev \
    && docker-php-ext-install -j"$(nproc)" mbstring pdo_mysql \
    && rm -rf /var/lib/apt/lists/*

# Only the public directory is exposed by Apache. Application code, SQL and
# uploaded evidence remain outside the document root.
RUN sed -ri 's!/var/www/html!/var/www/html/public!g' \
      /etc/apache2/sites-available/*.conf /etc/apache2/apache2.conf \
    && printf '<Directory /var/www/html/public>\nOptions -Indexes\nAllowOverride None\nRequire all granted\n</Directory>\n' \
      > /etc/apache2/conf-available/fareline.conf \
    && a2enconf fareline \
    && a2enmod headers

COPY docker/php.ini /usr/local/etc/php/conf.d/fareline.ini
COPY . /var/www/html/
COPY docker/entrypoint.sh /usr/local/bin/fareline-entrypoint

RUN chmod 0755 /usr/local/bin/fareline-entrypoint \
    && mkdir -p /var/www/html/storage/uploads \
    && chown -R www-data:www-data /var/www/html/storage

WORKDIR /var/www/html
EXPOSE 80

ENTRYPOINT ["fareline-entrypoint"]
CMD ["apache2-foreground"]
