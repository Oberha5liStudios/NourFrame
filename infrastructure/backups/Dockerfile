FROM golang:1.25.5-bookworm AS age
RUN CGO_ENABLED=0 go install filippo.io/age/cmd/age@v1.4.0

FROM postgres:18.1-bookworm
RUN apt-get update \
    && apt-get install --yes --no-install-recommends ca-certificates rclone \
    && rm -rf /var/lib/apt/lists/* \
    && mkdir -p /backups \
    && chown backup:backup /backups
COPY --from=age /go/bin/age /usr/local/bin/age
COPY --chmod=755 infrastructure/backups/backup-loop.sh /usr/local/bin/backup-loop
COPY --chmod=755 scripts/backup-once.sh /usr/local/bin/backup-once
USER backup
ENTRYPOINT ["/usr/local/bin/backup-loop"]

