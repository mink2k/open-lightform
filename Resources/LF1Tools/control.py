#!/usr/bin/env python3
"""Play, Pause, Stopp und Szenenwahl über die gRPC-Steuerung (Port 50051).

Die Nachrichten stammen aus einem Netzwerkmitschnitt von Lightform Creator mit
einem LF1. Nur die Standardbibliothek: kein grpcio oder h2 nötig.

Aufruf: control.py play|pause|stop|slide <IPv4-Adresse> [Szene ab 0]
"""
import ipaddress
import socket
import struct
import sys
import time

COMMANDS = {
    'play': bytes.fromhex('d2c7c1d10c'),
    'pause': bytes.fromhex('f2f7d7c805'),
    'stop': bytes.fromhex('bae1ba60'),
    'slide': bytes.fromhex('92ddd9d307'),
}
SLIDE_INDEX = bytes.fromhex('a0e4d49c08')
REQUEST_ID = 1000


def varint(value):
    out = bytearray()
    while value > 127:
        out.append((value & 127) | 128)
        value >>= 7
    out.append(value)
    return bytes(out)


def field(tag, payload):
    return tag + varint(len(payload)) + payload


def message(command, slide=0, request_id=REQUEST_ID):
    # Szene 0 wird wie bei Creator als leere Nachricht gesendet.
    inner = SLIDE_INDEX + varint(slide) if command == 'slide' and slide else b''
    return b'\x08' + varint(request_id) + field(b'\x12', field(COMMANDS[command], inner))


def is_reply(data, command, request_id=REQUEST_ID):
    head = b'\x08' + varint(request_id) + b'\x1a'
    if not data.startswith(head):
        return False
    body = data[len(head):]
    return body[1:].startswith(COMMANDS[command])


def frame(kind, flags, stream, payload=b''):
    return len(payload).to_bytes(3, 'big') + struct.pack('>BBI', kind, flags, stream) + payload


def text(value):
    return bytes([len(value)]) + value.encode()


def headers(authority):
    block = b'\x83\x86\x01' + text(authority) + b'\x04' + text('/metarpc.MetaRPC/Talk')
    for name, value in (('content-type', 'application/grpc'), ('te', 'trailers'),
                        ('api-version', '1.3.2')):
        block += b'\x00' + text(name) + text(value)
    return block


def send(host, command, slide=0, port=50051, timeout=6):
    request = message(command, slide)
    deadline = time.monotonic() + timeout
    with socket.create_connection((host, port), timeout=timeout) as sock:
        sock.sendall(b'PRI * HTTP/2.0\r\n\r\nSM\r\n\r\n' + frame(4, 0, 0)
                     + frame(1, 4, 1, headers(f'{host}:{port}'))
                     + frame(0, 0, 1, b'\x00' + len(request).to_bytes(4, 'big') + request))
        raw = grpc = b''
        while time.monotonic() < deadline:
            chunk = sock.recv(65535)
            if not chunk:
                break
            raw += chunk
            while len(raw) >= 9 and len(raw) >= 9 + int.from_bytes(raw[:3], 'big'):
                size = int.from_bytes(raw[:3], 'big')
                kind, flags = raw[3], raw[4]
                payload, raw = raw[9:9 + size], raw[9 + size:]
                if kind == 4 and not flags & 1:
                    sock.sendall(frame(4, 1, 0))
                elif kind == 6 and not flags & 1:
                    sock.sendall(frame(6, 1, 0, payload))
                elif kind in (3, 7) or (kind == 1 and flags & 1):
                    raise ValueError('LF1 hat die Verbindung abgelehnt.')
                elif kind == 0:
                    if size:
                        credit = size.to_bytes(4, 'big')
                        sock.sendall(frame(8, 0, 0, credit) + frame(8, 0, 1, credit))
                    grpc += payload
                    while len(grpc) >= 5 and len(grpc) >= 5 + int.from_bytes(grpc[1:5], 'big'):
                        end = 5 + int.from_bytes(grpc[1:5], 'big')
                        data, grpc = grpc[5:end], grpc[end:]
                        if is_reply(data, command):
                            return
    raise ValueError('LF1 hat den Befehl nicht bestätigt.')


def main(argv):
    if len(argv) not in (3, 4) or argv[1] not in COMMANDS:
        sys.exit('Aufruf: control.py play|pause|stop|slide <IPv4-Adresse> [Szene ab 0]')
    try:
        host = str(ipaddress.IPv4Address(argv[2]))
        slide = int(argv[3]) if len(argv) == 4 else 0
        if not 0 <= slide < 1000:
            raise ValueError('Ungültige Szenennummer.')
        send(host, argv[1], slide)
    except (ValueError, OSError) as err:
        sys.exit('Fehler: ' + str(err))


if __name__ == '__main__':
    main(sys.argv)
