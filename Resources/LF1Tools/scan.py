import argparse
import ipaddress
from pathlib import Path
import queue
import tempfile
import time
import urllib.request

FILES = ('invMaskDistance.png','projector.jpg','invDisparity.png','projector1.jpg','camera.jpg','disparity.png','mask.png')
# Candidate isolated from message 24 in the single-scan recording.
REQUEST = bytes.fromhex('08011218c2958bf30f12a293a7be0a0ca8eaa89b0901f89bc7830a03')
ACK = bytes.fromhex('08011a06c2958bf30f00')
STATUS = bytes.fromhex('92efcc8904')
PHASE = bytes.fromhex('f8d1f2b209')

def phase(message):
    # Only inspect the scan-status event, never generic acknowledgements.
    if STATUS not in message or not message.endswith(tuple(PHASE + bytes([v]) for v in range(1,6))):
        return None
    return message[-1]

def scan(host):
    import grpc
    requests = queue.Queue()
    requests.put(REQUEST)
    try:
        with grpc.insecure_channel(host+':50051') as channel:
            talk = channel.stream_stream('/metarpc.MetaRPC/Talk')
            active = False
            accepted = False
            for message in talk(iter(requests.get,None),timeout=300):
                if message == ACK:
                    accepted = True
                    print('Scan-Anfrage bestätigt.',flush=True)
                stage = phase(message)
                if accepted and stage in (2,3,4,5):
                    if not active: print('Musterlauf oder Verarbeitung aktiv.',flush=True)
                    active = True
                if accepted and active and stage == 1 and bytes.fromhex('fde69083050000c842') in message:
                    return
            raise RuntimeError('Stream endete ohne bestätigten Scanabschluss.')
    finally:
        requests.put(None)

class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None

def download(host, parent, *, lfc=False):
    handlers = [urllib.request.ProxyHandler({})]
    if lfc:
        handlers.append(NoRedirect())
    opener = urllib.request.build_opener(*handlers)
    with tempfile.TemporaryDirectory(dir=parent) as tmp:
        work = Path(tmp)/'result'
        work.mkdir()
        for name in FILES:
            url = f'http://{host}:7345/scan/0/{name}'
            request = urllib.request.Request(url, method='GET') if lfc else url
            with opener.open(request,timeout=20) as res:
                data=res.read(48*1024*1024+1)
            signature = b'\x89PNG\r\n\x1a\n' if name.endswith('.png') else b'\xff\xd8'
            if len(data)>48*1024*1024 or not data.startswith(signature):
                raise ValueError('Unerwartete Bilddaten: '+name)
            (work/name).write_bytes(data)
        from uuid import uuid4
        prefix = 'LFC-Scan-' if lfc else 'LF1-Scan-'
        dest=parent/(prefix+time.strftime('%Y%m%d-%H%M%S')+'-'+uuid4().hex[:6])
        work.rename(dest)
        print('Gespeichert:',dest)

def main(argv=None):
    cli=argparse.ArgumentParser()
    cli.add_argument('action',choices=['abrufen','scannen','lfc-abrufen'])
    cli.add_argument('host',type=ipaddress.IPv4Address)
    cli.add_argument('folder',type=Path)
    args=cli.parse_args(argv)
    try:
        if args.action=='scannen':scan(str(args.host))
        download(str(args.host),args.folder,lfc=args.action=='lfc-abrufen')
    except Exception as exc:
        raise SystemExit('Vorgang beendet: '+str(exc))

if __name__=='__main__':
    main()
