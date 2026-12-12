# Home Assistant "Container" install: core only, no Supervisor or add-ons.
FROM ghcr.io/home-assistant/home-assistant:2026.10.1

COPY entrypoint.sh /usr/local/bin/bottle-entrypoint.sh
COPY run_ha.py /usr/local/lib/bottle/run_ha.py
# Found ahead of /bin/go2rtc via PATH (set in the entrypoint).
COPY go2rtc-wrapper.sh /usr/local/lib/bottle/bin/go2rtc
RUN chmod +x /usr/local/bin/bottle-entrypoint.sh /usr/local/lib/bottle/bin/go2rtc

# Bypass the image's s6-overlay /init: Bottle already supervises the container
# (--restart=unless-stopped), and HA is the only process we need.
ENTRYPOINT ["/usr/local/bin/bottle-entrypoint.sh"]
