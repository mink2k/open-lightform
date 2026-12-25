#!/usr/bin/env python3
import argparse
import hashlib
import http.client
import ipaddress
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import uuid
import zipfile

ROOT = Path(__file__).resolve().parent
VIDEO = 'Slide_1/Slide_1-content.mp4'
MASK = 'Slide_1/Slide_1-audioReactiveMask.png'
ALL_SCENES = 'AllScenesLoop'

def pack(source, dest, name, loop=False, slide_name=None):
    if dest.exists():
        raise ValueError('Zieldatei existiert bereits.')
    if not shutil.which('ffmpeg') or not shutil.which('ffprobe'):
        raise ValueError('Eigene Videos benötigen ffmpeg und ffprobe im PATH.')
    with tempfile.TemporaryDirectory(dir=dest.parent) as tmp:
        base = Path(tmp)
        def convert(*args):
            subprocess.run(['ffmpeg','-nostdin','-v','error',*map(str,args)],check=True)
        movie = base/'slide.mp4'
        convert('-i',source,'-map','0:v:0','-an','-vf',
                'scale=1920:1080:force_original_aspect_ratio=decrease,pad=1920:1080:(ow-iw)/2:(oh-ih)/2,setsar=1,fps=30',
                '-c:v','libx264','-pix_fmt','yuv420p','-movflags','+faststart',movie)
        duration = float(subprocess.check_output(['ffprobe','-v','error','-show_entries','format=duration',
                                                 '-of','default=nw=1:nk=1',movie],text=True))
        if not duration > 0:
            raise ValueError('Leeres Video.')
        convert('-i',movie,'-frames:v','1','-pix_fmt','rgba',base/'preview.png')
        manifest = json.loads((ROOT/'vorlage.json').read_text())
        manifest.update(name=name,id=str(uuid.uuid4()))
        if slide_name:
            manifest['slides'][0]['name'] = slide_name
        manifest['slides'][0].update(id=str(uuid.uuid4()),looping='true' if loop else 'false',duration=f'{duration:.3f}'.rstrip('0').rstrip('.')+'s')
        archive = base/'show.zip'
        with zipfile.ZipFile(archive,'w',zipfile.ZIP_DEFLATED,allowZip64=False) as z:
            z.write(base/'preview.png','thumb.jpg')
            z.write(movie,VIDEO)
            z.write(ROOT/'maske.png',MASK)
            z.writestr('manifest.json',json.dumps(manifest,indent=4))
        os.link(archive,dest)

def sequence(folder, dest, title, mode, repeats):
    if not repeats or any(n < 1 or n > 32 for n in repeats):
        raise ValueError('Erwartet werden 1 bis 32 Durchläufe je Szene.')
    with tempfile.TemporaryDirectory(dir=folder) as temp:
        work = Path(temp)
        def join(lines, output):
            playlist = work/'sequence.txt'
            playlist.write_text('\n'.join(lines)+'\n')
            subprocess.run(['ffmpeg','-nostdin','-v','error','-f','concat','-safe','1',
                            '-i',str(playlist),'-c','copy',str(output)],check=True)

        lines = []
        packages = []
        for index,count in enumerate(repeats):
            source = folder/f'scene-{index}.mp4'
            clip = work/f'clip-{index}.mp4'
            subprocess.run(['ffmpeg','-nostdin','-v','error','-i',str(source),'-an',
                            '-vf','fps=30,setsar=1','-c:v','libx264','-pix_fmt','yuv420p',
                            '-video_track_timescale','90000',str(clip)],check=True)
            part = [f"file '{clip.name}'"]*count
            if mode == 'loop':
                lines.extend(part)
            else:
                joined = work/f'slide-{index}.mp4'
                join(part,joined)
                archive = work/f'slide-{index}.zip'
                # Jede Szene bleibt anwählbar und läuft für sich in Schleife.
                pack(joined,archive,title,loop=True)
                packages.append(archive)
        if mode == 'loop':
            joined = work/'sequence.mp4'
            join(lines,joined)
            pack(joined,dest,ALL_SCENES,loop=True,slide_name=ALL_SCENES)
            return

        names_file = folder/'names.json'
        names = json.loads(names_file.read_text()) if names_file.exists() else []
        manifest = None
        export = work/'slides.zip'
        with zipfile.ZipFile(export,'w',zipfile.ZIP_DEFLATED,allowZip64=False) as out:
            for index,archive in enumerate(packages):
                with zipfile.ZipFile(archive) as piece:
                    single = json.loads(piece.read('manifest.json'))
                    slide = single['slides'][0].copy()
                    if manifest is None:
                        manifest = dict(single,slides=[])
                        out.writestr('thumb.jpg',piece.read('thumb.jpg'))
                    prefix = f'Slide_{index+1}'
                    slide.update(name=names[index] if index<len(names) else f'Szene {index+1}',
                                 content=f'{prefix}/{prefix}-content.mp4',
                                 audioReactiveMask=f'{prefix}/{prefix}-audioReactiveMask.png')
                    for old,key in [(VIDEO,'content'),(MASK,'audioReactiveMask')]:
                        with piece.open(old) as src,out.open(slide[key],'w') as dst:
                            shutil.copyfileobj(src,dst)
                    manifest['slides'].append(slide)
            out.writestr('manifest.json',json.dumps(manifest))
        os.link(export,dest)


def send(path, address, port=7346):
    host = str(ipaddress.IPv4Address(address))
    with path.open('rb') as data:
        with zipfile.ZipFile(data) as z:
            m = json.loads(z.read('manifest.json'))
            project = uuid.UUID(m['id'])
            expected = {'thumb.jpg','manifest.json'}
            slides = m['slides']
            if not slides:
                raise ValueError('Keine Folien im Paket.')
            for i,slide in enumerate(slides,1):
                prefix = f'Slide_{i}/Slide_{i}'
                if slide['content'] != prefix+'-content.mp4' or slide['audioReactiveMask'] != prefix+'-audioReactiveMask.png':
                    raise ValueError('Ungültige Medienzuordnung.')
                expected.update([slide['content'],slide['audioReactiveMask']])
            if set(z.namelist()) != expected or z.testzip():
                raise ValueError('Ungültiges Show-Paket.')
        data.seek(0)
        checksum = hashlib.md5()
        for block in iter(lambda:data.read(1024*1024),b''):
            checksum.update(block)
        size = data.tell()
        data.seek(0)
        conn = http.client.HTTPConnection(host,port,timeout=120)
        try:
            conn.request('POST','/playback/upload',body=data,headers={
                'User-Agent':'Lightform HTTP Client','Accept':'*/*',
                'Content-Type':'application/lightform+zip','Content-Name':f'Project-{project}.zip',
                'Content-MD5':checksum.hexdigest(),'Content-Length':str(size)})
            response = conn.getresponse()
            body = response.read(4096)
            if response.status != 200 or json.loads(body).get('status') != 'Success':
                raise ValueError(f'LF1 hat den Upload nicht bestätigt (HTTP {response.status}).')
        finally:
            conn.close()
    print('LF1 bestätigt den Upload. Bitte die tatsächliche Projektion prüfen.')

if __name__ == '__main__':
    cli = argparse.ArgumentParser()
    cmds = cli.add_subparsers(dest='action',required=True)
    create = cmds.add_parser('pack')
    create.add_argument('video',type=Path)
    create.add_argument('zip',type=Path)
    create.add_argument('title',nargs='?')
    timeline = cmds.add_parser('sequence')
    timeline.add_argument('folder',type=Path)
    timeline.add_argument('zip',type=Path)
    timeline.add_argument('title')
    timeline.add_argument('mode',choices=['loop','scenes'])
    timeline.add_argument('repeats',nargs='+',type=int)
    upload = cmds.add_parser('send')
    upload.add_argument('zip',type=Path)
    upload.add_argument('ip')
    args = cli.parse_args()
    try:
        if args.action=='pack':
            pack(args.video,args.zip,args.title or args.video.stem)
        elif args.action=='sequence':
            sequence(args.folder,args.zip,args.title,args.mode,args.repeats)
        else:
            send(args.zip,args.ip)
            import control
            control.send(args.ip,'play')
            print('Play gesendet.')
    except (ValueError, OSError, KeyError, zipfile.BadZipFile, subprocess.CalledProcessError,http.client.HTTPException) as err:
        sys.exit('Fehler: '+str(err))
