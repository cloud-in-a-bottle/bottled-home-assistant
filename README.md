# bottled-home-assistant

[Home Assistant](https://www.home-assistant.io/) packaged as a Cloud in a Bottle app.

This is the "Home Assistant Container" install type: Home Assistant Core from the official `ghcr.io/home-assistant/home-assistant` image, without the Supervisor or add-ons. Run anything you'd have used an add-on for (Mosquitto, Zigbee2MQTT, Z-Wave JS UI, ...) as its own Bottle app, or on another machine.

## How it works

- **Host networking.** The manifest sets `network_host = true`, so HA shares the Bottle host's network and can discover LAN devices via mDNS and SSDP, reach them by IP, and receive events they push back. The install page will warn that this disables network isolation: HA can reach other apps' loopback ports on the host.
- **Loopback only.** With host networking any port HA opens would be reachable from the LAN (or internet), bypassing the router's owner auth. HA binds `127.0.0.1` on the port Bottle allocates (`BOTTLE_LOCAL_PORT`) and trusts the router's `X-Forwarded-For` from loopback. As a backstop, any TCP listener HA or an integration tries to open on another address is refused, and the bundled go2rtc (camera streaming) is pinned to loopback. A Bottle-level host firewall would be the sturdier fix; this only covers HA's own processes.
- **Config.** The HA config dir is the app's permanent data dir. On first start the entrypoint writes a minimal `configuration.yaml`; after that it's yours to edit. HA's HTTP settings (bind address, port, proxy trust) are managed by the entrypoint and reset on every start, so changes made to them in HA's UI won't stick.
- **No s6.** The image's s6-overlay init is bypassed. Bottle supervises the container and HA is the only process.

Access is behind Bottle's owner login, and HA asks for its own login on top of that. Onboarding (creating the HA user) happens on first visit.

## Where it works

Local devices are only reachable if the Bottle host is on the same LAN as them:

- **Dedicated home server** (Pi, spare desktop): everything works as described here.
- **VM on a home machine:** QEMU's default NAT networking blocks multicast, so discovery won't work. Devices added by IP still will. Use bridged networking for full LAN access.
- **Cloud VPS:** there's no LAN. Only cloud-based integrations work, or you can reach home devices by IP over a VPN such as Tailscale.

## Known limitations

- **DHCP discovery** doesn't work. The log shows `aiodhcpwatcher: Cannot watch for dhcp packets: Operation not permitted`, because rootless containers can't open raw sockets on the host network. mDNS and SSDP discovery still work, and anything can be added manually.
- **Bluetooth** doesn't work: the container can't reach the host's Bluetooth stack. Use [ESPHome Bluetooth proxies](https://esphome.io/components/bluetooth_proxy.html) instead.
- **USB Zigbee/Z-Wave sticks** aren't wired up. Bottle does allow `/dev/ttyUSB*` and `/dev/ttyACM*` in `devices`, but rootless podman also needs the host user to have access to the device. That's untested. A network-attached coordinator, or Zigbee2MQTT/Z-Wave JS elsewhere, avoids the problem.
- **Companion mobile app and webhooks** can't get past Bottle's owner login, since `public_paths` is empty. Making HA's paths public would fix that, relying on HA's own auth, but it exposes HA to the internet.
- HA's zeroconf advertises itself on the LAN (`_home-assistant._tcp`), but it only listens on loopback, so LAN clients that find it can't connect.
- **Integrations that need LAN devices to connect in** (UPnP/DLNA and Sonos push events, HomeKit Bridge, Emulated Hue, LAN webhooks) lose those features, since HA can't listen on the LAN.
- **UDP is not restricted.** mDNS (5353) and SSDP (1900) listen on all interfaces for discovery. On a host with a public IP, those are reachable from the internet.

## Updating Home Assistant

Bump the image tag in the `Dockerfile` and the version in `cloudinabottle.toml`.
