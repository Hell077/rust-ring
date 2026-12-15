import subprocess as sp
from pathlib import Path
from tempfile import TemporaryDirectory
import hashlib
import os
def run(*args):
    return sp.check_output(args,stderr=sp.STDOUT,text=True).strip()
exe=Path('target/Rust Ring.app/Contents/MacOS/rust-ring').absolute()
with TemporaryDirectory(prefix='Ring тест ') as temp:
    d=Path(temp)
    photo=d/'Фото 1.png'
    video=d/'Клип 1.mp4'
    sound=d/'Звук 1.wav'
    silent=d/'silent.mp4'
    run('magick','-size','320x240','gradient:blue-red',photo)
    run('ffmpeg','-v','error','-f','lavfi','-i','testsrc2=s=320x240:d=2','-f','lavfi','-i','sine=d=2','-shortest',video)
    run('ffmpeg','-v','error','-i',video,'-vn',sound)
    run('ffmpeg','-v','error','-i',video,'-an',silent)
    progress_dir=d/'progress'
    progress_dir.mkdir()
    status=sp.check_output([exe,'run','2×','',progress_dir,video],
                           env={**os.environ,'RING_PROGRESS':'1'},text=True)
    assert 'ring_seconds=1\n' in status and 'out_time_us=' in status and 'progress=end' in status,status
    failures=[]
    count=0
    for file in [photo,video,sound,silent]:
        digest=hashlib.sha256(file.read_bytes()).digest()
        for row in run(exe,'menu',file).splitlines()[1:]:
            for action in row.split('|')[1:]:
                if file==silent and action not in ['Соединить','2×','Разделить']: continue
                if action in ['Убрать фон','Скрыть лица и текст','Подписать','QR-код','Распознать текст','Создать PDF'] or (row.startswith("Файл|") and action!="ZIP"):continue
                value={'Ширина':'160','Высота':'120','Масштаб':'50','Сжать JPG':'70','Обрезать':'100x100+0+0','Цвет фона':'00ff00','Кадр в PNG':'0','Обрезать видео':'120:120:0:0','Фрагмент':'0 1','Разделить':'1','Лимит МБ':'1'}.get(action,'')
                group=action in ['Коллаж','Вертикально','Горизонтально','Соединить']
                count+=1
                out=d/str(count)
                out.mkdir()
                try:
                    run(exe,'run',action,value,out,file,*([file] if group else []))
                    files=list(out.iterdir())
                    assert files and all(p.stat().st_size>0 for p in files),action
                    if action=='Квадрат':assert run('magick','identify','-format','%wx%h',files[0])=='240x240'
                    if action=='Соединить':assert float(run('ffprobe','-v','error','-show_entries','format=duration','-of','csv=p=0',files[0]))>=3.9
                except sp.CalledProcessError as e:failures.append((file.name,action,e.output[:200]))
        assert hashlib.sha256(file.read_bytes()).digest()==digest
    print(count,failures)
    assert not failures
