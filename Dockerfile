# Broccers — Dockerfile multi-stage
# Stage 1 : build (Dart compile-exe : serveur + CLI + TUI)
# Stage 2 : runtime (Debian slim minimal)
#
# Build HERMÉTIQUE : les packages SG sont vendorés dans .sgvendor/ par
# `tools/docker-prep.sh` (à lancer AVANT `docker compose build`) — aucun accès
# git/SSH requis. Workspace restreint (pubspec.docker.yaml) sans br_web (Flutter),
# donc image `dart:stable` légère. Le web est buildé à part (`flutter build web`)
# et servi par nginx (cf docker-compose.yml).

# ============================================================================
# STAGE 1 — BUILD
# ============================================================================
FROM dart:stable AS build

WORKDIR /app

# Workspace restreint (backend + outils, sans br_web) + closure SG vendorée +
# override hermétique redirigeant les git deps vers .sgvendor/.
COPY pubspec.docker.yaml ./pubspec.yaml
COPY .sgvendor/ ./.sgvendor/
COPY .sgvendor/pubspec_overrides.docker.yaml ./pubspec_overrides.yaml

# Sources pure-Dart uniquement.
COPY packages/br_core/ ./packages/br_core/
COPY packages/br_server/ ./packages/br_server/
COPY packages/br_cli/ ./packages/br_cli/
COPY scripts/ ./scripts/

RUN dart pub get

# Binaires natifs : serveur + CLI + TUI.
RUN dart compile exe packages/br_server/bin/server.dart -o /app/br_server
RUN dart compile exe packages/br_cli/bin/br.dart -o /app/br
RUN dart compile exe packages/br_cli/bin/br_tui.dart -o /app/br-tui

# ============================================================================
# STAGE 2 — RUNTIME
# ============================================================================
FROM debian:bookworm-slim

# Dépendances runtime : SQLite (binding sqlite3 via ffi), certs HTTPS,
# curl (healthcheck), tzdata.
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
      libsqlite3-0 \
      ca-certificates \
      curl \
      tzdata && \
    rm -rf /var/lib/apt/lists/*
# Note : le serveur charge SQLite via un fallback `.so.0` en Dart
# (applySqliteLinuxFallback) — pas besoin du paquet -dev ni de symlink.

ENV TZ=Europe/Paris

RUN mkdir -p /app/data /app/docs && \
    groupadd -r broccers && useradd -r -g broccers -d /app -s /sbin/nologin broccers && \
    chown -R broccers:broccers /app/data /app/docs

WORKDIR /app

# Serveur + outils (CLI/TUI disponibles via `docker exec broccers_server br …`).
COPY --from=build --chown=broccers:broccers /app/br_server /app/br_server
COPY --from=build --chown=broccers:broccers /app/br /usr/local/bin/br
COPY --from=build --chown=broccers:broccers /app/br-tui /usr/local/bin/br-tui

# Docs servies par br_server via /docs/*.
COPY --chown=broccers:broccers docs/ /app/docs/

ENV BR_HOST=0.0.0.0
ENV BR_PORT=8444
ENV BR_DATA_DIR=/app/data
ENV BR_DB_PATH=/app/data/broc.db
ENV BR_SERVER_URL=http://localhost:8444
ENV DOCKER_CONTAINER=1

HEALTHCHECK --interval=30s --timeout=5s --start-period=5s --retries=3 \
  CMD curl -fs http://localhost:${BR_PORT}/api/health || exit 1

USER broccers

EXPOSE 8444

ENTRYPOINT ["/app/br_server"]
