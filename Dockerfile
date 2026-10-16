# Home Assistant "Container" install: core only, no Supervisor or add-ons.
FROM ghcr.io/home-assistant/home-assistant:2026.10.1

COPY entrypoint.sh /usr/local/bin/bottle-entrypoint.sh
RUN chmod +x /usr/local/bin/bottle-entrypoint.sh

# Bypass the image's s6-overlay /init: Bottle already supervises the container
# (--restart=unless-stopped), and HA is the only process we need.
ENTRYPOINT ["/usr/local/bin/bottle-entrypoint.sh"]
