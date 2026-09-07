FROM debian:bookworm-backports

RUN apt-get -y update && apt-get install -y mariadb-server && rm -rf /var/lib/apt/lists/* && \
    mkdir -p /var/run/mysqld /run/secrets && chown -R mysql:mysql /var/lib/mysql /var/run/mysqld /run/secrets

COPY tools/setdb.sh /setdb.sh

RUN chmod +x ./setdb.sh

ENTRYPOINT ["/setdb.sh"]