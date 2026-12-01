# SPDX-License-Identifier: AGPL-3.0-only
# Rebuild the server components of the pinned healthy Mayflower image.
FROM node:20-bookworm@sha256:8f693eaa7e0a8e71560c9a82b55fd54c2ae920a2ba5d2cde28bac7d1c01c9ba5 AS build
WORKDIR /work/server

COPY Common/package.json Common/npm-shrinkwrap.json ./Common/
COPY DocService/package.json DocService/npm-shrinkwrap.json ./DocService/
COPY FileConverter/package.json FileConverter/npm-shrinkwrap.json ./FileConverter/
RUN --mount=type=cache,target=/root/.npm \
    npm ci --no-audit --prefix Common && \
    npm ci --no-audit --prefix DocService && \
    npm ci --no-audit --prefix FileConverter && \
    npm install --no-audit -g @yao-pkg/pkg@6.5.1

COPY . .
ARG TARGETARCH
RUN --mount=type=cache,target=/root/.pkg-cache \
    set -eu; \
    case "$TARGETARCH" in amd64) arch=x64 ;; arm64) arch=arm64 ;; *) exit 1 ;; esac; \
    mkdir -p /out; \
    tar --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner --exclude=node_modules \
        -czf /out/server-source.tar.gz .; \
    sed -i "s/^const buildVersion = .*;/const buildVersion = '9.3.1';/" Common/sources/commondefines.js; \
    (cd DocService && pkg . --target "node20-linux-$arch" --node-options="--max_old_space_size=4096" --output /out/docservice); \
    (cd FileConverter && pkg . --target "node20-linux-$arch" --node-options="--max_old_space_size=4096" --output /out/converter)

FROM ghcr.io/mayflower/documentserver@sha256:f371d2014ad06ae02c4aaad85efe1c71fc3d2e86a542bdd5fffc55f998dc3b83
ARG SOURCE_REVISION
LABEL org.opencontainers.image.revision="$SOURCE_REVISION"
COPY --from=build /out/docservice /var/www/onlyoffice/documentserver/server/DocService/docservice
COPY --from=build /out/converter /var/www/onlyoffice/documentserver/server/FileConverter/converter
COPY --from=build /out/server-source.tar.gz /usr/share/doc/documentserver/server-source.tar.gz
