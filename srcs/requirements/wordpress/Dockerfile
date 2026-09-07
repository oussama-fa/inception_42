FROM debian:bookworm-backports

RUN apt-get update -y && apt-get install -y curl php8.2-fpm php8.2-mysql mariadb-client && rm -rf /var/lib/apt/lists/*

RUN curl -O https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli.phar \
    && chmod +x wp-cli.phar \
    && mv wp-cli.phar /usr/local/bin/wp

COPY tools/setwp.sh /setwp.sh

RUN chmod +x setwp.sh && mkdir -p /var/www/html

WORKDIR /var/www/html

ENTRYPOINT ["/setwp.sh"]