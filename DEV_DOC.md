# Developer Documentation

## 1. Setting Up the Environment From Scratch

### Prerequisites

- Docker Engine and Docker Compose v2 installed on the host.
- A user with permission to create directories under `/home/oufarah/data/` (used for persistent
  bind-mounted volumes).

### Configuration files to create before the first build

**`srcs/.env`** — non-sensitive configuration read by all three services via `env_file`.
It must at least define:

```
DOMAIN_NAME=XXXXXX
SQLDB_NAME=XXXXXX
SQLDB_USER=XXXXXX
WP_TITLE=XXXXXX
WP_ADMIN_USER=XXXXXX
WP_ADMIN_EMAIL=XXXXXX
WP_USER=XXXXXX
WP_USER_EMAIL=XXXXXX
```

**`secrets/db_pass.txt`** and **`secrets/wp_admin_pass.txt`** — one line each, containing the
MariaDB user password and the WordPress admin password respectively. These files are referenced by
the `secrets:` section of `srcs/docker-compose.yml` and mounted read-only inside the containers at
`/run/secrets/<name>`. They must never be committed to Git (they are listed in `.gitignore`).

Note: the WordPress entrypoint also expects a `WP_USER_PASSWORD` variable for the secondary author
account created by `wp user create`; if it is not already defined in `.env`, add it there since it
is not passed as a Docker secret in the current Compose file.

## 2. Building and Launching the Project

The root `Makefile` drives everything through `docker compose -f srcs/docker-compose.yml`.
Typical targets:

| Target | Effect |
|---|---|
| `make` / `make up` | Creates host data directories, builds images, starts all containers detached |
| `make build` | Builds the three images without starting containers |
| `make down` | Stops and removes containers and the `inception` network (keeps volumes/data) |
| `make clean` | Removes containers, networks, and the named Docker volumes |
| `make fclean` | Full reset: removes containers, images, volumes, and the host data directories |
| `make re` | Equivalent to `make fclean` followed by `make up` |

Under the hood, the first build:

1. **MariaDB** — `apt-get install mariadb-server`, creates `/var/run/mysqld` and `/run/secrets`,
   then hands off to `tools/setdb.sh` as `ENTRYPOINT`. On first run, `setdb.sh` starts `mariadb`
   locally, reads the DB password from `/run/secrets/db_password`, creates the database and the
   application user with `CREATE DATABASE` / `CREATE USER` / `GRANT ALL PRIVILEGES`, then restarts
   the server in the foreground via `mysqld_safe --bind-address=0.0.0.0` so it stays reachable from
   other containers.

2. **WordPress** — installs `php8.2-fpm`, `php8.2-mysql`, and `wp-cli`. `tools/setwp.sh` waits (up
   to 30 retries, 2s apart) for MariaDB to accept connections, then, if `wp-config.php` does not
   already exist, downloads WordPress core, generates `wp-config.php` with the DB credentials,
   installs the site (`wp core install`) with the admin credentials read from
   `/run/secrets/wp_admin_password`, creates a secondary `author` user, fixes ownership/permissions
   on `/var/www/html`, and finally starts `php-fpm8.2 -F` in the foreground, listening on
   `0.0.0.0:9000`.

3. **NGINX** — installs `nginx` and `openssl`, generates a self-signed TLS certificate at build
   time (`CN=oufarah.42.fr`), copies `conf/default.conf` into `/etc/nginx/conf.d/`, and runs
   `nginx -g daemon off;`. The config listens on 443 with TLSv1.2/TLSv1.3, serves
   `/var/www/html` as the document root, and proxies `.php` requests to `wordpress:9000` via
   FastCGI.

Compose ensures `wordpress` starts after `mariadb`, and `nginx` after both, via `depends_on`; the
30-retry loop in `setwp.sh` is what actually guarantees MariaDB is ready to accept connections
before WordPress tries to configure itself, since `depends_on` alone only waits for the container
to start, not for the service inside it to be ready.

## 3. Managing Containers and Volumes

Useful commands beyond the Makefile targets:

- `docker compose -f srcs/docker-compose.yml ps` — list the project's containers and their status.
- `docker compose -f srcs/docker-compose.yml logs -f <service>` — follow a single service's logs
  (`mariadb`, `wordpress`, or `nginx`).
- `docker exec -it mariadb bash` / `docker exec -it wordpress bash` — get a shell inside a running
  container for debugging.
- `docker volume inspect mariadb_volume` / `docker volume inspect wordpress_volume` — check a
  volume's mount point and driver options.
- `docker network inspect inception` — check which containers are attached to the network and
  their internal IPs/hostnames.
- `docker compose -f srcs/docker-compose.yml build --no-cache <service>` — force a clean rebuild
  of a single service's image after editing its Dockerfile.

## 4. Data Storage and Persistence

Both stateful services use named volumes backed by bind mounts (declared with the `local` driver
and `type: none, o: bind` options in `docker-compose.yml`), pointing at fixed paths on the host:

- **`mariadb_volume`** → `/home/oufarah/data/db`, mounted into the `mariadb` container at
  `/var/lib/mysql`. Holds all database files.
- **`wordpress_volume`** → `/home/oufarah/data/wp`, mounted into both the `wordpress` and `nginx`
  containers at `/var/www/html`. Holds the WordPress core files, themes, plugins, and uploads;
  it is shared with NGINX so it can serve static assets directly.

Because these are bind mounts to explicit host directories rather than anonymous Docker-managed
volumes, the data survives `docker compose down`, container removal, and image rebuilds — it is
only deleted by `make fclean`, which explicitly removes those host directories. The `setdb.sh` and
`setwp.sh` entrypoint scripts both check for existing data (`wp-config.php` for WordPress; the
database itself for MariaDB via `CREATE ... IF NOT EXISTS`) before re-running their initial setup,
so restarting the stack does not overwrite existing data.
