#!/usr/bin/env python3
"""Prüft nur lesend, welche LF1-Schnittstellen ein Lightform-Gerät anbietet.

Aufruf: python3 Tools/probe_device.py 192.168.1.50
Öffnet TCP-Verbindungen und liest per GET die Bilder des letzten Scans.
Es wird weder gescannt noch hochgeladen oder abgespielt.
"""
import http.client
import ipaddress
import socket
import sys

PORTS = {50051: 'gRPC (Steuerung, Scan)', 7344: 'Livebild',
         7345: 'Scanbilder', 7346: 'Show-Upload'}
FILES = ('projector.jpg', 'projector1.jpg', 'camera.jpg', 'mask.png',
         'disparity.png', 'invDisparity.png', 'invMaskDistance.png')


def port_open(host, port):
    try:
        with socket.create_connection((host, port), timeout=3):
            return True
    except OSError:
        return False


def scan_file(host, name, port=7345):
    conn = http.client.HTTPConnection(host, port, timeout=10)
    try:
        conn.request('GET', '/scan/0/' + name)
        response = conn.getresponse()
        start = response.read(8)
        magic = b'\x89PNG\r\n\x1a\n' if name.endswith('.png') else b'\xff\xd8'
        kind = 'Bild' if start.startswith(magic) else 'kein passendes Bild'
        return f'HTTP {response.status}, {kind}'
    except (OSError, http.client.HTTPException) as err:
        return f'Fehler: {err}'
    finally:
        conn.close()


def main(argv):
    if len(argv) != 2:
        sys.exit('Aufruf: python3 probe_device.py <IPv4-Adresse>')
    try:
        host = str(ipaddress.IPv4Address(argv[1]))
    except ValueError:
        sys.exit('Ungültige IPv4-Adresse.')
    found = {}
    for port, label in PORTS.items():
        found[port] = port_open(host, port)
        print(f'Port {port:5}  {label:24} {"offen" if found[port] else "nicht erreichbar"}')
    if found[7345]:
        for name in FILES:
            print(f'  /scan/0/{name:22} {scan_file(host, name)}')


if __name__ == '__main__':
    main(sys.argv)
