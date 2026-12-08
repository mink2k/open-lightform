#!/usr/bin/env python3
"""LF1 experimental session, capture-derived startup messages.

Unlike v1.2 this does NOT flood the gRPC stream with invented sequential
message identifiers or an unverified 150 ms heartbeat. The connection is kept
open, incoming HTTP/2 flow control is serviced, and the actual LF1 responses
are monitored. This is not a verified live-mode activation protocol.
"""
import sys, socket, time, signal
import h2.connection, h2.config, h2.events

host = sys.argv[1] if len(sys.argv)>1 else '127.0.0.1'
initial = [
    (14,'92ddd9d30700'),
    (16,'ba84c19b0c0e80c5f5d002b80880c7b0f605800f'),
    (17,'ca96d0970c23b2a3b69a0614d8b7a647ff01f09cacc70dff01c0bf8cbf0fff01f5abf4db0f00000040'),
    (18,'9ad3eaea0d12d596f8ee030000c8c285c6b9d50e0000c8c2'),
    (19,'fafc9b8308058a89bf4100'),
    (20,'b2a8eabd0f00'),
]

def varint(value):
    result=bytearray()
    while value>127:
        result.append((value & 127)|128)
        value >>= 7
    result.append(value)
    return bytes(result)

def grpc_message(number, payload):
    protobuf=b'\x08'+varint(number)+b'\x12'+varint(len(payload))+payload
    return b'\x00'+len(protobuf).to_bytes(4,'big')+protobuf

running=True
def stop(*_):
    global running
    running=False
signal.signal(signal.SIGINT,stop)
signal.signal(signal.SIGTERM,stop)

try:
    conn=h2.connection.H2Connection(config=h2.config.H2Configuration(client_side=True,header_encoding='utf-8'))
    with socket.create_connection((host,50051),timeout=6) as sock:
        sock.settimeout(0.5)
        conn.initiate_connection()
        sock.sendall(conn.data_to_send())
        sid=conn.get_next_available_stream_id()
        conn.send_headers(sid,[(':method','POST'),(':scheme','http'),(':authority',f'{host}:50051'),(':path','/metarpc.MetaRPC/Talk'),('content-type','application/grpc'),('te','trailers'),('api-version','1.3.2'),('user-agent','OpenLightStudio/1.3'),('grpc-accept-encoding','identity')],end_stream=False)
        sock.sendall(conn.data_to_send())
        for number,hex_payload in initial:
            conn.send_data(sid,grpc_message(number,bytes.fromhex(hex_payload)))
            sock.sendall(conn.data_to_send())
        print('LF1-gRPC-Sitzung offen; keine unbestätigten Heartbeats',flush=True)
        last_report=time.monotonic()
        count=0
        while running:
            try:
                data=sock.recv(65535)
                if not data:
                    print('LF1 hat die gRPC-Verbindung geschlossen',flush=True)
                    break
                for event in conn.receive_data(data):
                    if isinstance(event,h2.events.DataReceived):
                        count+=1
                        conn.acknowledge_received_data(event.flow_controlled_length,event.stream_id)
                    elif isinstance(event,(h2.events.StreamEnded,h2.events.StreamReset)):
                        print('LF1 hat den gRPC-Stream beendet',flush=True)
                        running=False
                outgoing=conn.data_to_send()
                if outgoing:
                    sock.sendall(outgoing)
            except socket.timeout:
                pass
            if time.monotonic()-last_report>=10:
                print('gRPC-Sitzung aktiv; Antwortframes:',count,flush=True)
                last_report=time.monotonic()
except Exception as exc:
    print('LF1-gRPC-Fehler:',str(exc),flush=True)
    sys.exit(1)
