FROM php:8.3-cli AS test
RUN pecl install pcov && docker-php-ext-enable pcov
ADD https://phar.phpunit.de/phpunit-11.5.0.phar /usr/local/bin/phpunit
WORKDIR /app
RUN mkdir -p reports
COPY . .
CMD ["php","/usr/local/bin/phpunit","--coverage-clover","reports/coverage.xml","--coverage-filter","includes","--log-junit","reports/junit.xml","tests"]

FROM php:8.3-apache
RUN docker-php-ext-install pdo_mysql \
 && mv "$PHP_INI_DIR/php.ini-production" "$PHP_INI_DIR/php.ini" \
 && echo '<?php header("Location: /besoins/login.php");' > /var/www/html/index.php
COPY --chown=root:root . /var/www/html/besoins/
RUN cd /var/www/html/besoins && rm -rf sql tests k8s terraform monitoring scripts \
 && mkdir -p /var/www/html/besoins/uploads/pieces_jointes \
 && chown -R www-data:www-data /var/www/html/besoins/uploads \
 && printf '<Directory /var/www/html/besoins/uploads>\n php_admin_flag engine off\n Options -Indexes\n</Directory>\n' > /etc/apache2/conf-enabled/uploads.conf
HEALTHCHECK CMD curl -fsS http://localhost/besoins/health.php || exit 1
