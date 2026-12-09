FROM rclone/rclone:1.71.2 AS rclone

FROM mcr.microsoft.com/azure-cli:2.93.0
COPY --from=rclone /usr/local/bin/rclone /usr/local/bin/rclone
COPY sync.sh /usr/local/bin/sync-gdrive-to-az
ENTRYPOINT ["/usr/local/bin/sync-gdrive-to-az"]
