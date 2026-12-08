#!/usr/bin/env python3
"""Read-only LF1 HTTP/2/gRPC diagnostic stream. Sends HEADERS but no DATA commands."""
import socket, sys, time, re
try:
    import h2.connection, h2.config, h2.events
except ImportError:
    print('FEHLER: Python-Paket h2 fehlt. Terminal: python3 -m pip install h2', flush=True)
    sys.exit(1)

ip = sys.argv[1] if len(sys.argv) > 1 else '127.0.0.1'

def emit(s): print(s, flush=True)

class Framer:
    def __init__(self): self.buf = bytearray(); self.count = 0
    def feed(self, data):
        self.buf.extend(data)
        while len(self.buf) >= 5:
            size = int.from_bytes(self.buf[1:5], 'big')
            if size > 16000000: raise ValueError('gRPC-Nachricht zu groß')
            if len(self.buf) < size + 5: return
            compressed = self.buf[0]
            payload = bytes(self.buf[5:5+size]); del self.buf[:5+size]
            self.count += 1
            if compressed:
                emit(f'Nachricht {self.count}: komprimiert ({size} Bytes)')
            else:
                texts = []
                for item in re.findall(rb'[\x20-\x7e]{5,}', payload):
                    txt = item.decode('ascii', 'replace').strip()
                    if txt and txt not in texts: texts.append(txt)
                emit(f'Nachricht {self.count}: {size} Bytes' + (' | ' + ' | '.join(texts[:12]) if texts else ''))

try:
    config = h2.config.H2Configuration(client_side=True, header_encoding='utf-8')
    conn = h2.connection.H2Connection(config=config)
    framer = Framer()
    with socket.create_connection((ip, 50051), timeout=8) as sock:
        sock.settimeout(2)
        conn.initiate_connection(); sock.sendall(conn.data_to_send())
        sid = conn.get_next_available_stream_id()
        conn.send_headers(sid, [
            (':method', 'POST'), (':scheme', 'http'), (':authority', f'{ip}:50051'),
            (':path', '/metarpc.MetaRPC/Talk'), ('content-type', 'application/grpc'),
            ('te', 'trailers'), ('api-version', '1.3.2'),
            ('user-agent', 'openlight-readonly/0.1'), ('grpc-accept-encoding', 'identity')
        ], end_stream=False)
        sock.sendall(conn.data_to_send())
        emit('HTTP/2-Stream geöffnet; warte auf LF1 …')
        while True:
            try: raw = sock.recv(65535)
            except socket.timeout: continue
            if not raw: emit('LF1 hat Verbindung beendet'); break
            for event in conn.receive_data(raw):
                if isinstance(event, h2.events.ResponseReceived):
                    emit('gRPC verbunden: ' + str(dict(event.headers)))
                elif isinstance(event, h2.events.DataReceived):
                    framer.feed(event.data)
                    conn.acknowledge_received_data(event.flow_controlled_length, event.stream_id)
                elif isinstance(event, h2.events.TrailersReceived):
                    emit('gRPC-Trailer: ' + str(dict(event.headers)))
                elif isinstance(event, (h2.events.StreamEnded, h2.events.StreamReset)):
                    emit('Stream beendet'); sys.exit(0)
            outgoing = conn.data_to_send()
            if outgoing: sock.sendall(outgoing)
except Exception as e:
    emit('FEHLER: ' + str(e))
    sys.exit(1)
