"""Run Home Assistant, refusing any TCP listener that isn't on loopback.

The container shares the host's network, so a listener on any other address
would be reachable from the LAN or internet without going through the Bottle
router's auth. UDP is left alone: mDNS/SSDP discovery needs it.
"""

import ipaddress
import runpy
import socket
import sys
from typing import Any


def _is_loopback(host: str) -> bool:
    try:
        addr = ipaddress.ip_address(host.split("%", 1)[0])
    except ValueError:
        return False
    if isinstance(addr, ipaddress.IPv6Address) and addr.ipv4_mapped is not None:
        addr = addr.ipv4_mapped
    return addr.is_loopback


_original_listen = socket.socket.listen


def _guarded_listen(self: socket.socket, *args: Any) -> None:
    if self.family in (socket.AF_INET, socket.AF_INET6):
        host, port = self.getsockname()[:2]
        if not _is_loopback(host):
            raise PermissionError(f"Refusing to listen on {host}:{port}: only loopback is allowed in this app")
    _original_listen(self, *args)


socket.socket.listen = _guarded_listen  # type: ignore[method-assign,assignment]

sys.argv = ["homeassistant", *sys.argv[1:]]
runpy.run_module("homeassistant", run_name="__main__", alter_sys=True)
