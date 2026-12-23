"""Open Lightform Windows preview: offline renderer and single-surface editor."""
import io
import json
import math
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import tkinter as tk
from tkinter import filedialog, messagebox, ttk
from uuid import uuid4
from zipfile import ZipFile, ZIP_DEFLATED

from PIL import Image, ImageDraw, ImageOps, ImageTk

SIZE = 1920,1080
FPS = 30
EFFECTS = ('Solid color', 'Animated color stripes', 'Pulsing loop')
ASSETS = Path(getattr(sys, '_MEIPASS', Path(__file__).resolve().parents[1] / 'Resources' / 'LF1Tools'))

def render(size, points, effect, phase):
    w,h=size
    img=Image.new('RGB',size)
    mask=Image.new('L',size)
    ImageDraw.Draw(mask).polygon([(round(x*w),round(y*h)) for x,y in points], fill=255)
    pattern=Image.new('RGB',size)
    if effect==0:
        pattern.paste((35,172,255),(0,0,w,h))
    elif effect==1:
        d=ImageDraw.Draw(pattern)
        step=max(3,w//8); offset=round(phase*step*3)
        palette=[(40,190,255),(228,60,156),(95,60,230)]
        for i in range(-3,12):
            x=i*step+offset
            d.rectangle((x,0,x+step-1,h),fill=palette[i%3])
    else:
        p=(1-math.cos(2*math.pi*phase))/2
        pattern.paste((int(40+180*p),int(40+110*p),int(160+80*p)),(0,0,w,h))
    img.paste(pattern,mask=mask)
    return img

def export(path, points, effect, seconds=4):
    def save(src,dst):
        # Update only after encoder/archive succeeded.
        os.replace(src,dst)
    with tempfile.TemporaryDirectory(dir=path.parent) as folder:
        base=Path(folder)
        movie=base/'show.mp4'
        encoder=os.environ.get('OL_FFMPEG') or shutil.which('ffmpeg')
        if not encoder:
            raise RuntimeError('FFmpeg was not found. Install FFmpeg with libx264, put it on PATH and reopen Open Lightform. The editor and effects previews work without FFmpeg.')
        flags=getattr(subprocess,'CREATE_NO_WINDOW',0)
        args=[encoder,'-nostdin','-v','error','-f','rawvideo','-pix_fmt','rgb24','-s','1920x1080','-r','30','-i','-','-an','-c:v','libx264','-pix_fmt','yuv420p','-movflags','+faststart',str(movie)]
        with tempfile.TemporaryFile() as errors, subprocess.Popen(args,stdin=subprocess.PIPE,stderr=errors,creationflags=flags) as proc:
            try:
                for f in range(seconds*FPS):
                    proc.stdin.write(render(SIZE,points,effect,f/(seconds*FPS)).tobytes())
                proc.stdin.close()
            except BrokenPipeError:
                pass
            finally:
                if not proc.stdin.closed:
                    proc.stdin.close()
            if proc.wait():
                errors.seek(0)
                raise RuntimeError(errors.read().decode(errors='replace')[-1200:] or 'Video encoder failed.')
        if path.suffix.lower()=='.mp4':
            return save(movie,path)
        manifest=json.loads((ASSETS/'vorlage.json').read_text(encoding='utf-8'))
        manifest.update(name=path.stem,id=str(uuid4()))
        manifest['slides'][0].update(id=str(uuid4()),looping='true',duration=f'{seconds}s')
        thumb=io.BytesIO()
        render(SIZE,points,effect,0).save(thumb,format='PNG')
        archive=base/'show.zip'
        with ZipFile(archive,'w',ZIP_DEFLATED,allowZip64=False) as z:
            z.writestr('thumb.jpg',thumb.getvalue())
            z.write(movie,'Slide_1/Slide_1-content.mp4')
            z.write(ASSETS/'maske.png','Slide_1/Slide_1-audioReactiveMask.png')
            z.writestr('manifest.json',json.dumps(manifest,indent=4))
        save(archive,path)

def app():
    import threading
    import queue
    root=tk.Tk()
    root.title('Open Lightform | Windows LF1 Preview')
    root.minsize(820,560)
    tools=ttk.Frame(root,padding=8)
    tools.pack(fill='x')
    text=tk.StringVar(value='Import projector.jpg or use the demo. Click corners to draw one surface.')
    ttk.Label(root,textvariable=text,padding=8).pack(side='bottom',fill='x')
    canvas=tk.Canvas(root,bg='#191d27',highlightthickness=0)
    canvas.pack(fill='both',expand=True)
    effect=ttk.Combobox(tools,values=EFFECTS,state='readonly',width=23)
    effect.current(0)
    points=[]
    state={'scan':None,'preview':False,'frame':0,'rect':None,'tk':None}
    results=queue.Queue()
    def refresh():
        w,h=canvas.winfo_width(),canvas.winfo_height()
        scale=max(1,min(w/16,h/9))
        iw,ih=max(1,int(16*scale)),max(1,int(9*scale))
        x,y=(w-iw)//2,(h-ih)//2
        state['rect']=x,y,iw,ih
        scan=state['scan']
        base=Image.new('RGB',(iw,ih),'#202736')
        if state['preview']:
            phase=(state['frame']%120)/120
            base=render((iw,ih),points,effect.current(),phase) if len(points)>=3 else Image.new('RGB',(iw,ih))
            state['frame']+=1
        elif scan is not None:
            base=ImageOps.pad(scan,(iw,ih),color='black')
        else:
            d=ImageDraw.Draw(base)
            for i in range(1,8):
                d.line((iw*i/8,0,iw*i/8,ih),fill='#465064')
            for i in range(1,6):
                d.line((0,ih*i/6,iw,ih*i/6),fill='#465064')
        state['tk']=ImageTk.PhotoImage(base)
        canvas.delete('all')
        canvas.create_image(x,y,anchor='nw',image=state['tk'])
        if not state['preview']:
            p=[(x+a*iw,y+b*ih) for a,b in points]
            if len(p)>=3:
                canvas.create_polygon(*sum((list(v) for v in p),[]),fill='',outline='#ffd75a',width=2)
            if len(p)==2:
                canvas.create_line(*p[0],*p[1],fill='#ffd75a',width=2)
            for a,b in p:
                canvas.create_oval(a-4,b-4,a+4,b+4,fill='#ffd75a',outline='')
    def timer():
        if state['preview']:
            refresh()
        root.after(33,timer)
    def add(e):
        x,y,w,h=state['rect']
        if not state['preview'] and x<=e.x<=x+w and y<=e.y<=y+h:
            points.append(((e.x-x)/w,(e.y-y)/h)); refresh()
    def open_scan():
        f=filedialog.askopenfilename(filetypes=[('Scan image','*.jpg *.jpeg *.png')])
        if f:
            try:
                with Image.open(f) as source:
                    if source.width*source.height>20000000:
                        raise ValueError('Scan exceeds 20 megapixels.')
                    img=ImageOps.exif_transpose(source).convert('RGB')
                state.update(scan=img,preview=False); points.clear(); refresh()
                text.set('Click at least three corners around the target surface.')
            except (OSError,ValueError,Image.DecompressionBombError) as e:
                messagebox.showerror('Could not load scan',str(e))
    def undo():
        if points:
            points.pop()
        state.update(preview=False); refresh()
    def demo():
        state.update(scan=None,preview=False); points[:]=[(.16,.19),(.82,.24),(.76,.79),(.22,.76)]; refresh()
    def toggle():
        if not state['preview'] and len(points)<3:
            return messagebox.showinfo('Draw a surface','Select at least three corners or click Demo.')
        state['preview']=not state['preview']; refresh()
    def write(kind):
        if len(points)<3:
            return messagebox.showinfo('Draw a surface','Select at least three corners or click Demo.')
        f=filedialog.asksaveasfilename(defaultextension=kind,filetypes=[('LF1 show package' if kind=='.zip' else 'Video',f'*{kind}')])
        if not f:
            return
        if Path(f).suffix.lower()!=kind:
            return messagebox.showerror('Invalid extension',f'Use the {kind} extension.')
        chosen=list(points); mode=effect.current()
        for b in exports:
            b.state(['disabled'])
        text.set('Exporting 4 seconds at 1920 × 1080…')
        def work():
            try:
                export(Path(f),chosen,mode)
                results.put(None)
            except Exception as e:
                results.put(str(e))
        threading.Thread(target=work,daemon=True).start()
        def poll():
            if results.empty():
                return root.after(150,poll)
            err=results.get()
            for b in exports:
                b.state(['!disabled'])
            text.set('Export complete: '+Path(f).name if err is None else 'Export failed.')
            if err:
                messagebox.showerror('Export failed',err)
        poll()
    for label,cb in [('Open scan',open_scan),('Demo',demo),('Undo corner',undo),('Preview / edit',toggle)]:
        ttk.Button(tools,text=label,command=cb).pack(side='left',padx=2)
    effect.pack(side='left',padx=4)
    exports=[]
    for label,kind in [('Export MP4','.mp4'),('Export LF1 ZIP','.zip')]:
        b=ttk.Button(tools,text=label,command=lambda k=kind:write(k)); b.pack(side='left',padx=2); exports.append(b)
    canvas.bind('<Button-1>',add); canvas.bind('<Configure>',lambda _:refresh())
    timer()
    root.mainloop()

if __name__=='__main__':
    if sys.argv[1:]==['--gui-smoke']:
        root=tk.Tk()
        root.withdraw()
        image=ImageTk.PhotoImage(render((160,90),[(0,0),(1,0),(1,1),(0,1)],0,0))
        assert image.width()==160
        root.update()
        root.destroy()
    elif len(sys.argv)==3 and sys.argv[1]=='--smoke-test':
        out=Path(sys.argv[2])
        polygon=[(.15,.2),(.8,.2),(.7,.8),(.2,.8)]
        for i in range(3):
            frame=render((160,90),polygon,i,0)
            assert frame.getpixel((0,0))==(0,0,0)
            assert frame.getpixel((80,45))!=(0,0,0)
            assert frame.tobytes()==render((160,90),polygon,i,1).tobytes()
            if i:
                assert frame.tobytes()!=render((160,90),polygon,i,.5).tobytes()
        export(out,polygon,2,1)
        export(out.with_suffix('.mp4'),polygon,1,1)
        with ZipFile(out) as z:
            assert z.testzip() is None
            assert set(z.namelist())=={'thumb.jpg','manifest.json','Slide_1/Slide_1-content.mp4','Slide_1/Slide_1-audioReactiveMask.png'}
            assert json.loads(z.read('manifest.json'))['slides'][0]['looping']=='true'
    else:
        app()
