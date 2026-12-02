FROM php:8.3-apache

# PDO MySQL powers the application database connection. The MySQL client is
# included for the one-time schema import task described in the deployment guide.
RUN apt-get update \
    && apt-get install -y --no-install-recommends default-mysql-client libonig-dev \
    && docker-php-ext-install -j"$(nproc)" mbstring pdo_mysql \
    && rm -rf /var/lib/apt/lists/*

# Only the public directory is exposed by Apache. Application code, SQL and
# uploaded evidence remain outside the document root.
# PHP's Apache image requires prefork. Disable alternative MPMs and assert that
# exactly one MPM is loaded so an invalid image fails during build, not startup.
RUN sed -ri 's!/var/www/html!/var/www/html/public!g' \
      /etc/apache2/sites-available/*.conf /etc/apache2/apache2.conf \
    && printf '<Directory /var/www/html/public>\nOptions -Indexes\nAllowOverride None\nRequire all granted\n</Directory>\n' \
      > /etc/apache2/conf-available/fareline.conf \
    && a2enconf fareline \
    && for module in mpm_event mpm_worker; do \
         if [ -e "/etc/apache2/mods-enabled/${module}.load" ]; then a2dismod "$module"; fi; \
       done \
    && a2enmod mpm_prefork headers \
    && mpm_count="$(apachectl -M 2>/dev/null | grep -Ec 'mpm_[[:alnum:]_]+_module' || true)" \
    && if [ "$mpm_count" -ne 1 ]; then echo "Expected exactly one Apache MPM; found $mpm_count" >&2; exit 1; fi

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
