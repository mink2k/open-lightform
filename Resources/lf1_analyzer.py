#!/usr/bin/env python3
"""Passive LF1 gRPC/HTTP2 capture inspector. Python 3 stdlib only.
Usage: python3 lf1_analyzer.py lf1_startup.pcap
"""
import sys,struct,socket,collections,re

def capture(path):
    streams=collections.defaultdict(list)
    with open(path,'rb') as f:
        magic=f.read(4)
        if magic not in (b'\xd4\xc3\xb2\xa1',b'\xa1\xb2\xc3\xd4'):
            raise ValueError('Only classic Ethernet pcap files supported')
        endian='<' if magic==b'\xd4\xc3\xb2\xa1' else '>'
        rest=f.read(20)
        if len(rest)!=20 or struct.unpack(endian+'I',rest[-4:])[0]!=1:
            raise ValueError('Only Ethernet captures supported')
        while True:
            hdr=f.read(16)
            if not hdr:break
            if len(hdr)!=16:raise ValueError('Truncated pcap record')
            _,_,size,_=struct.unpack(endian+'IIII',hdr)
            pkt=f.read(size)
            if len(pkt)!=size:raise ValueError('Truncated packet')
            if len(pkt)<54 or pkt[12:14]!=b'\x08\x00':continue
            ip=14
            if pkt[ip]>>4!=4 or pkt[ip+9]!=6:continue
            ihl=(pkt[ip]&15)*4;tcp=ip+ihl
            if len(pkt)<tcp+20:continue
            src=socket.inet_ntoa(pkt[ip+12:ip+16]);dst=socket.inet_ntoa(pkt[ip+16:ip+20])
            sport,dport,seq=struct.unpack('!HHI',pkt[tcp:tcp+8]);offset=(pkt[tcp+12]>>4)*4
            data=pkt[tcp+offset:]
            if data and (sport==50051 or dport==50051):
                streams[(src,sport,dst,dport)].append((seq,data))
    for key,parts in streams.items():
        parts.sort();end=parts[0][0];result=bytearray()
        for seq,data in parts:
            if seq>end:raise ValueError('Missing TCP data in '+str(key))
            skip=max(0,end-seq)
            if skip<len(data):result.extend(data[skip:]);end=seq+len(data)
        yield key,bytes(result)

def varint(b,pos):
    n=0
    for i in range(10):
        if pos>=len(b):raise ValueError('Truncated varint')
        x=b[pos];pos+=1;n|=(x&127)<<(7*i)
        if x<128:return n,pos
    raise ValueError('Invalid varint')

def protobuf_fields(b):
    pos=0;fields=[]
    while pos<len(b):
        tag,pos=varint(b,pos);number,wire=tag>>3,tag&7
        if not number:raise ValueError('Invalid field number')
        if wire==0:value,pos=varint(b,pos)
        elif wire==1:value=b[pos:pos+8];pos+=8
        elif wire==2:
            length,pos=varint(b,pos);value=b[pos:pos+length];pos+=length
            if len(value)!=length:raise ValueError('Truncated field')
        elif wire==5:value=b[pos:pos+4];pos+=4
        else:raise ValueError('Unsupported wire type '+str(wire))
        fields.append((number,wire,value))
    return fields

def strings(data):
    return [x.decode('utf-8','replace') for x in re.findall(rb'[\x20-\x7e]{5,}',data)]

def frames(data):
    off=24 if data.startswith(b'PRI * HTTP/2.0\r\n\r\nSM\r\n\r\n') else 0
    while off+9<=len(data):
        n=int.from_bytes(data[off:off+3],'big');typ=data[off+3];sid=int.from_bytes(data[off+5:off+9],'big')&0x7fffffff
        payload=data[off+9:off+9+n]
        if len(payload)!=n:raise ValueError('Incomplete HTTP/2 frame')
        yield typ,sid,payload
        off+=9+n

def main(path):
    for key,data in capture(path):
        direction='LF1 -> Mac' if key[1]==50051 else 'Mac -> LF1'
        print('\n'+direction, key[0]+':'+str(key[1]),'->',key[2]+':'+str(key[3]))
        count=0
        for typ,sid,frame in frames(data):
            if typ!=0:continue
            pos=0
            while pos+5<=len(frame):
                compressed=frame[pos];size=int.from_bytes(frame[pos+1:pos+5],'big');pos+=5
                payload=frame[pos:pos+size]
                if len(payload)!=size:raise ValueError('Incomplete gRPC message')
                pos+=size;count+=1
                print('  message',count,'stream',sid,'bytes',size,'compressed',bool(compressed))
                try:
                    fields=protobuf_fields(payload)
                    print('    outer fields:',', '.join('%d(wire=%d%s)'%(n,w,', value='+str(v) if w==0 else ', bytes='+str(len(v))) for n,w,v in fields))
                except ValueError as e:print('    protobuf parse error:',e)
                ss=strings(payload)
                if ss:print('    strings:',', '.join(repr(s) for s in ss[:24]))
        print('  total messages:',count)
if __name__=='__main__':
    if len(sys.argv)!=2:sys.exit('Usage: python3 lf1_analyzer.py file.pcap')
    main(sys.argv[1])
