# User Documentation

## 1. System Overview

This project is a containerized web infrastructure managed via Docker Compose. It provides the
following interconnected services:

- **NGINX:** the single entry point to the stack, listening on port 443 and enforcing
  TLSv1.2/TLSv1.3 encryption.
- **WordPress:** a PHP-based website running on PHP-FPM 8.2.
- **MariaDB:** the database engine storing all WordPress data (posts, pages, users, settings).

## 2. Start and Stop

All tasks are handled through the Makefile located at the root of the repository.

**Build and Start:** `make` (or `make up`) creates the required host data directories, builds the
Docker images if needed, and starts all containers in detached mode.

**Build Only:** `make build` builds the Docker images without starting any containers.

**Stop Services:** `make down` stops all running containers and removes them along with the
internal Docker network, while preserving the volumes and host data.

**Clean:** `make clean` stops and removes all containers, networks, and Docker volumes created by
the Compose project.

**Full Cleanup:** `make fclean` performs a complete reset: it removes containers, networks,
volumes and images used by the project, and deletes all persistent data from the host directories.

## 3. Access and Administration

Once the services are running, the website is accessible via the configured domain name:

**Main Website:** `https://oufarah.42.fr`

**Admin Dashboard:** `https://oufarah.42.fr/wp-admin`

Note: access is strictly via HTTPS (port 443). NGINX is the only service exposed to the host;
MariaDB and WordPress/PHP-FPM are only reachable from inside the Docker network.

## 4. Credentials and Secrets

For security reasons, no credentials are stored in the Dockerfiles, the Compose file, or the Git
history.

- Non-sensitive configuration (domain name, database name, database user, WordPress site title,
  admin/user login names and emails) is defined in `srcs/.env`.
- Sensitive passwords (`db_password`, `wp_admin_password`) are defined as Docker secrets, backed
  by plain text files under a `secrets/` directory at the project root (e.g.
  `secrets/db_pass.txt`, `secrets/wp_admin_pass.txt`). These files are excluded from Git via
  `.gitignore`.

You can update the site title, admin username/email, database name, or domain by editing
`srcs/.env` and the two files in `secrets/` before the first build. Changing them after the first
build will not affect an already-initialized WordPress installation, since the data persists on the
host.

## 5. Service Verification

To confirm that the infrastructure is operational:

**Container Status:** run `docker ps`. You should see three containers (`mariadb`, `wordpress`,
`nginx`) with status `Up`.

**Network Integrity:** run `docker network ls` and confirm that the `inception` network is
present and attached to all three containers (`docker network inspect inception`).

**Volume Persistence:** run `docker volume ls` and confirm that `mariadb_volume` and
`wordpress_volume` are present. The actual data can also be checked directly on the host, under
`/home/oufarah/data/db` and `/home/oufarah/data/wp`.

**SSL Check:** run `curl -Ik https://oufarah.42.fr`. A successful HTTPS response confirms the
NGINX TLS configuration is working correctly.

**Logs:** if a service does not seem to work, `docker logs <container_name>` (e.g.
`docker logs wordpress`) shows the entrypoint script's output, which is useful to diagnose
database-connection or WordPress-installation issues.
