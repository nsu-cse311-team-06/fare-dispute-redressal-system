FROM php:8.3-apache

# PDO MySQL powers the application database connection. The MySQL client is
# included for the one-time schema import task described in the deployment guide.
RUN apt-get update \
    && apt-get install -y --no-install-recommends default-mysql-client libonig-dev \
    && docker-php-ext-install -j"$(nproc)" mbstring pdo_mysql \
    && rm -rf /var/lib/apt/lists/*

# Only the public directory is exposed by Apache. Application code, SQL and
# uploaded evidence remain outside the document root.
# PHP's Apache image requires prefork. Disable every other enabled MPM before
# enabling prefork, then assert the final Apache module list during the build.
RUN sed -ri 's!/var/www/html!/var/www/html/public!g' \
      /etc/apache2/sites-available/*.conf /etc/apache2/apache2.conf \
    && printf 'ServerName localhost\nAliasMatch ^/health/?$ /var/www/html/public/health/index.php\n<Directory /var/www/html/public>\nOptions -Indexes\nAllowOverride None\nRequire all granted\n</Directory>\n' \
      > /etc/apache2/conf-available/fareline.conf \
    && a2enconf fareline \
    && for module_file in /etc/apache2/mods-enabled/mpm_*.load; do \
         [ -e "$module_file" ] || continue; \
         module="${module_file##*/}"; \
         module="${module%.load}"; \
         if [ "$module" != "mpm_prefork" ]; then a2dismod "$module"; fi; \
       done \
    && a2enmod mpm_prefork headers \
    && mpm_count="$(apachectl -M 2>/dev/null | grep -Ec 'mpm_[[:alnum:]_]+_module' || true)" \
    && if [ "$mpm_count" -ne 1 ]; then echo "Expected exactly one Apache MPM; found $mpm_count" >&2; apachectl -M; exit 1; fi

COPY docker/php.ini /usr/local/etc/php/conf.d/fareline.ini
COPY public/ /var/www/html/public/
COPY src/ /var/www/html/src/
COPY storage/ /var/www/html/storage/
COPY fare_dispute_redressal.sql /var/www/html/fare_dispute_redressal.sql
COPY docker/entrypoint.sh /usr/local/bin/fareline-entrypoint

RUN chmod 0755 /usr/local/bin/fareline-entrypoint \
    && mkdir -p /var/www/html/storage/uploads \
    && chown -R www-data:www-data /var/www/html/storage

WORKDIR /var/www/html
EXPOSE 80

ENTRYPOINT ["fareline-entrypoint"]
CMD ["apache2-foreground"]
