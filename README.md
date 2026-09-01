*This project has been created as part of the 42 curriculum by oufarah.*

# Inception

## Description

Inception is a system administration project from the 42 curriculum. The goal is to build a small
production-style web infrastructure entirely from Docker containers, each service running in its
own container, built from a custom Dockerfile (no pre-built third-party images), and orchestrated
with Docker Compose.

The stack deployed in this project provides a WordPress website served over HTTPS, backed by a
MariaDB database, all managed through a single `docker-compose.yml` and a Makefile at the root of
the repository. The stack currently includes three mandatory services:

- **NGINX** — the only entry point of the infrastructure, terminating TLS on port 443.
- **WordPress** — a PHP-FPM 8.2 application server running the WordPress CMS.
- **MariaDB** — the database engine storing the WordPress data.

Each service is isolated in its own container, communicates with the others only through a
dedicated Docker network, and persists its data on the host through bind-mounted volumes.

## Instructions

### Requirements

- Docker and Docker Compose installed on the host.
- A `.env` file at `srcs/.env` defining the project variables (domain name, database name/user,
  WordPress title, admin and regular user credentials, etc.).
- A `secrets/` directory at the project root containing the password files referenced by
  `docker-compose.yml` (`db_pass.txt`, `wp_admin_pass.txt`). These files are never committed to
  Git and are excluded via `.gitignore`.

### Build and run

From the project root:

```
make          # build the images and start the stack in detached mode
```

The Makefile wraps the following steps:

1. Creates the host directories used for bind-mounted persistent data
   (`/home/oufarah/data/db` and `/home/oufarah/data/wp`).
2. Builds the three custom images (`mariadb`, `wordpress`, `nginx`) via
   `docker compose -f srcs/docker-compose.yml build`.
3. Starts the containers via `docker compose -f srcs/docker-compose.yml up -d`.

Other Makefile targets are available to stop the stack, clean containers/networks, or perform a
full reset (containers, images, volumes and host data). See `DEV_DOC.md` for the full list and
usage details.

Once running, the website is reachable at `https://<DOMAIN_NAME>` (as configured in `.env`, e.g.
`https://oufarah.42.fr`), and the WordPress admin panel at `https://<DOMAIN_NAME>/wp-admin`.

More detailed instructions are available in `USER_DOC.md` (end-user/administrator perspective) and
`DEV_DOC.md` (developer/setup perspective).

## Project Description — Docker Architecture

The project relies entirely on Docker: each service (MariaDB, WordPress, NGINX) is built from a
minimal `debian:bookworm` base image with only the packages strictly required to run that service,
following the "one process per container" philosophy. No `latest` tags, no pre-built DB/PHP/NGINX
images, and no `network: host` or infinite-loop hacks are used — each entrypoint script performs a
real setup sequence and then hands off to the actual foreground process (`mysqld_safe`, `php-fpm8.2
-F`, `nginx -g daemon off;`).

The three containers are attached to a single custom bridge network named `inception`, which
resolves service names as DNS hostnames (`mariadb`, `wordpress`) so containers can reach each other
without exposing internal ports to the host. Only NGINX publishes a port to the host (443), acting
as the single, TLS-terminated entry point to the whole stack.

Persistent data (the MariaDB database files and the WordPress installation/uploads) is stored
outside the containers, on bind-mounted host directories, so that data survives container restarts
and rebuilds. Sensitive values (database and WordPress admin passwords) are injected as Docker
secrets rather than plain environment variables, keeping them out of `docker inspect` output, image
layers, and process listings.

### Virtual Machines vs Docker

| | Virtual Machines | Docker |
|---|---|---|
| Isolation | Full OS, its own kernel, hypervisor-managed | Process-level isolation, shares the host kernel |
| Resource usage | Heavy: each VM needs its own OS, RAM, disk | Lightweight: containers share the kernel, start in seconds |
| Startup time | Tens of seconds to minutes | Sub-second to a few seconds |
| Portability | Large images, harder to move between hosts | Small images, easy to ship and reproduce |
| Use case here | Overkill for isolating three simple services | Fits the "one service, one container" model needed |

Docker was chosen because the project only needs process isolation between three cooperating
services, not full hardware/OS virtualization; it starts faster, uses fewer resources, and matches
the subject's explicit requirement to build custom containers rather than VMs.

### Secrets vs Environment Variables

| | Environment Variables | Docker Secrets |
|---|---|---|
| Storage | Visible in `docker inspect`, process env, `.env` file | Mounted as files under `/run/secrets/`, not in `inspect` output |
| Exposure risk | Higher — can leak into logs, image layers, child processes | Lower — read once from a file, never stored as an env var |
| Use in this project | Non-sensitive config (domain name, DB name, WP title/user names) | Sensitive values only (`db_password`, `wp_admin_password`) |

Non-sensitive configuration (domain name, database name, usernames) is passed through `.env`, which
is convenient and readable. Actual passwords are passed as Docker secrets, defined in
`docker-compose.yml` and backed by files under `secrets/` at the project root; each entrypoint
script reads them at runtime with `cat /run/secrets/<name>` instead of relying on an environment
variable, reducing the risk of the credentials being exposed.

### Docker Network vs Host Network

| | Host Network | Docker (bridge) Network |
|---|---|---|
| Isolation | None — containers share the host's network stack directly | Containers get their own private network, isolated from the host |
| Port exposure | Every container port is exposed on the host automatically | Only explicitly published ports (here, 443 on NGINX) reach the host |
| Service discovery | Manual (via IP/localhost) | Automatic DNS resolution by container/service name |

The project uses a dedicated bridge network (`inception`) instead of the host network. This means
MariaDB and PHP-FPM are never directly reachable from outside the stack — only NGINX exposes a port
— and services can reach each other by name (`mariadb`, `wordpress`), which is both safer and
required by the subject (host networking is not allowed).

### Docker Volumes vs Bind Mounts

| | Named Volumes | Bind Mounts |
|---|---|---|
| Location | Managed by Docker, under `/var/lib/docker/volumes/...` | An explicit path on the host filesystem |
| Visibility | Opaque to the user unless inspected | Directly visible/editable in a known host directory |
| Portability | More portable across hosts | Tied to a specific host path |
| Use here | — | Used for both `mariadb_volume` and `wordpress_volume` |

This project uses named volumes configured with the `local` driver and `bind` mount options,
pointing at fixed host paths (`/home/oufarah/data/db` and `/home/oufarah/data/wp`). This satisfies
the subject's requirement that data be stored at a specific, predictable location on the host
(under the user's home directory), while still being declared and referenced as Docker volumes in
`docker-compose.yml`.

## Resources

- [Docker documentation](https://docs.docker.com/)
- [Docker Compose documentation](https://docs.docker.com/compose/)
- [WordPress CLI (wp-cli) documentation](https://developer.wordpress.org/cli/commands/)
- [MariaDB documentation](https://mariadb.com/kb/en/documentation/)
- [NGINX documentation](https://nginx.org/en/docs/)
- 42 Inception subject PDF (provided by the school)

**AI usage:** an AI assistant (Claude) was used to help draft and structure the project's
documentation files (`README.md`, `USER_DOC.md`, `DEV_DOC.md`) based on the actual project
configuration files (Dockerfiles, `docker-compose.yml`, entrypoint scripts) and the requirements of
the subject. It was not used to write the Dockerfiles, shell scripts, or NGINX configuration
themselves, which were written manually.
