# Anki pins its Rust toolchain (rust-toolchain.toml); newer releases may fail
# to compile it. Dependabot bumps are checked by the validate workflow.
FROM rust:1.100-alpine AS builder

ARG ANKI_VERSION

RUN apk add --no-cache build-base protobuf

RUN cargo install --git https://github.com/ankitects/anki.git \
--tag ${ANKI_VERSION} \
--root /anki-server  \
--locked \
anki-sync-server

FROM alpine:3.25.0

# Default PUID and PGID values (can be overridden at runtime). Use these to
# ensure the files on the volume have the permissions you need.
ENV PUID=1000
ENV PGID=1000

COPY --from=builder /anki-server/bin/anki-sync-server /usr/local/bin/anki-sync-server

RUN apk add --no-cache su-exec


EXPOSE 8080

COPY --chmod=755 entrypoint.sh /entrypoint.sh

ENTRYPOINT ["/entrypoint.sh"]
CMD ["anki-sync-server"]

# anki-sync-server runs as PID 1 (su-exec execs it) and handles SIGINT but not
# SIGTERM, which PID 1 ignores by default: `docker stop` waited out the grace
# period and SIGKILLed it. SIGINT makes it exit cleanly right away.
STOPSIGNAL SIGINT

# Use the built-in healthcheck to avoid noisy HTTP log entries on every probe.
# The --healthcheck flag exits 0 if the server is healthy, 1 otherwise, and
# produces no stdout output.
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD anki-sync-server --healthcheck

VOLUME /anki_data

LABEL maintainer="Asier Zunzunegui <https://github.com/AsierZunzu>"
