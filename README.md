<img width="1012" alt="bbb-docker-banner" src="https://user-images.githubusercontent.com/1273169/141153216-0386cd4e-0aaf-473a-8f42-a048e52ed0d7.png">


# 📦 BigBlueButton 3.0 Docker (Community Maintenance Fork)

> **Fork Notice:** This repository (`thake/bbb-docker`) is a community maintenance fork of [`bigbluebutton/docker`](https://github.com/bigbluebutton/docker) (originally maintained by `@alangecker`) continuing the **BigBlueButton 3.0.x** Docker image series beyond `v3.0.39`, since upstream shifted active publishing to BigBlueButton 4.0.x.
>
> All published images are available on Docker Hub under [`docker.io/thake/bbb-docker-*`](https://hub.docker.com/u/thake).

Versions published: **`v3.0.40`**, **`v3.0.41`**, **`v3.0.42`**, **`v3.0.43`**, **`v3.0.44`** | [Changelog](CHANGELOG.md) | [Upstream](https://github.com/bigbluebutton/docker) | [Upgrading](docs/upgrading.md) | [Development](docs/development.md)

## Published Release Matrix (`docker.io/thake/*`)

| Git Tag | BigBlueButton | FreeSWITCH | `bbb-webrtc-recorder` | Hasura Engine | Nginx | Build Image (`bigbluebutton/bbb-build`) |
|---|---|---|---|---|---|---|
| `v3.0.40` | `v3.0.40` | `v1.11.3` | `v0.14.0` | `v2.49.3` | `1.31` | `v3.0.x-release--2026-10-21-133712` |
| `v3.0.41` | `v3.0.41` | `v1.11.4` | `v0.14.1` | `v2.49.3` | `1.31` | `v3.0.x-release--2026-11-19-140807` |
| `v3.0.42` | `v3.0.42` | `v1.11.4` | `v0.14.1` | `v2.49.3` | `1.31` | `v3.0.x-release--2026-11-19-140807` |
| `v3.0.43` | `v3.0.43` | `v1.11.4` | `v0.14.1` | `v2.50.7` | `1.31` | `v3.0.x-release--2026-11-19-140807` |
| `v3.0.44` | `v3.0.44` | `v1.11.5` | `v0.14.1` | `v2.50.7` | `1.31` | `v3.0.x-release--2026-12-09-114541` |

### Security Hardening Included (Backported from BBB 3.0.41+ / `bigbluebutton/docker` 4.0.3)
- `mod/base-java`: Pinned to `eclipse-temurin:21.0.13.1_2-jre-jammy` + `-XX:-UseBASE64Intrinsics` on Java services.
- `mod/bbb-web`: Supports `PAGE_TOKEN_SECRET` (with backwards-compatible fallback to `SHARED_SECRET`).
- `mod/nginx`: Upgraded to `nginx:1.31-alpine` with `http2 off;` (nginx2root mitigation) and Brotli request-body rejection (`415`, CVE-2026-111497 mitigation).
- `mod/freeswitch`: Added `libminiupnpc17`, `libnatpmp1`, and `libsrtp2-1` runtime libraries required by FreeSWITCH `v1.11.4`–`v1.11.5`.
- `mod/bbb-graphql-server`: Sets `HASURA_GRAPHQL_WEBSOCKET_QUEUE_SIZE=10000` for Hasura `v2.50.7`.

### Shared / Sidecar Images Published Under `docker.io/thake/*`
- `thake/bbb-docker-base-java:21`
- `thake/bbb-docker-webrtc-sfu:v2.24.0`
- `thake/bbb-docker-webrtc-recorder:v0.14.0`, `thake/bbb-docker-webrtc-recorder:v0.14.1`
- `thake/bbb-docker-webhooks:v3.6.0`
- `thake/bbb-docker-pads:v1.5.11`
- `thake/bbb-docker-etherpad:2.4.2-s8328b77-p88f3f6b`
- `thake/bbb-docker-periodic:v3.0.0`
- `thake/bbb-haproxy:3.0.9`

## Features
- Easy installation
- Greenlight included
- TURN server included
- Fully automated HTTPS certificates
- Full IPv6 support
- Runs on any major linux distributon (Debian, Ubuntu, CentOS,...)

## currently missing / broken
- NAT support
- bbb-transcription-controller
- livekit

## Requirements
- 4GB of RAM
- Linux (it will not work under Windows/WSL)
- Root access (bbb-docker uses host networking, so it won't work with Kubernetes, any "CaaS"-Service, etc.)
- Public IPv4 (expect issues with a firewall / NAT)
- firewall allows internal networking (e.g. for ufw: `ufw allow 10.7.7.0/24`)
- git installed

## Install production server
1. Ensure the requirements above are fulfilled (it really doesn't work without them)
2. Install docker-ce & docker-compose-plugin
    1. follow instructions
        * Debian: https://docs.docker.com/engine/install/debian/
        * CentOS: https://docs.docker.com/engine/install/centos/
        * Fedora: https://docs.docker.com/engine/install/fedora/
        * Ubuntu: https://docs.docker.com/engine/install/ubuntu/
    2. Ensure docker works with `$ docker run hello-world`
    3. Ensure you use a docker version ≥ 23.0 : `$ docker --version`
3. Clone this repository
   ```sh
   git clone https://github.com/thake/bbb-docker.git bbb-docker
   cd bbb-docker

   # main tracks BigBlueButton 3.0.x (or check out a specific tag like v3.0.44)
   git checkout main
   ```
4. Run setup:
   ```bash
   ./scripts/setup
   ```
5. (optional) Make additional configuration adjustments
   ```bash
   nano .env
   # always recreate the docker-compose.yml file after making any changes
   ./scripts/generate-compose
   ```
6. Start containers:
    ```bash
    docker compose up -d --no-build
    ```
7. If you use greenlight, you can create an admin account with:
    ```bash
    docker compose exec greenlight bundle exec rake admin:create
    ```

## Development setup
1. Clone this repository
   ```sh
   git clone --recurse-submodules https://github.com/thake/bbb-docker.git bbb-dev
   ```
2. Start dev server
   ```sh
   cd bbb-dev
   ./scripts/dev
   ```
3. Use API Mate with the link presented in the console to create & join a conference


## Further How-To's
<!-- - [Running behind NAT](docs/behind-nat.md) -->
- [Integration into an existing web server](docs/existing-web-server.md)

