#![cfg_attr(windows, windows_subsystem = "windows")]
#[cfg(not(target_os = "macos"))]
mod desktop;
#[cfg(any(test, not(target_os = "macos")))]
mod language;
use std::{
    env, fs,
    path::{Path, PathBuf},
    process::Command,
};
type Result<T> = std::result::Result<T, Box<dyn std::error::Error>>;
fn kind(p: &Path) -> &'static str {
    match p
        .extension()
        .unwrap_or_default()
        .to_string_lossy()
        .to_lowercase()
        .as_str()
    {
        "jpg" | "jpeg" | "png" | "heic" | "webp" | "gif" | "bmp" | "tif" | "tiff" | "avif"
        | "dng" | "svg" => "Фото",
        "mp4" | "mov" | "mkv" | "avi" | "webm" | "m4v" => "Видео",
        "m4a" | "wav" | "aiff" | "flac" | "mp3" | "ogg" | "aac" | "opus" => "Аудио",
        "pdf" => "PDF",
        "app" => "Приложение",
        _ if p.is_dir() => "Папка",
        _ => "Файлы",
    }
}
fn menu(files: &[PathBuf]) -> String {
    let k = files.first().map(|p| kind(p)).unwrap_or("Инструменты");
    let k = if files.iter().all(|p| kind(p) == k) {
        k
    } else {
        "Файлы"
    };
    let mut rows = vec![k];
    match k {
        "Фото" => rows.extend([
            "Формат|JPG|PNG|HEIC|WEBP|TIFF|BMP|AVIF|GIF",
            "Размер|Ширина|Высота|Масштаб|Миниатюра|Сжать JPG",
            "Кадр|Квадрат|16×9|4×3|Обрезать|Влево|Вправо|Отразить|Перевернуть",
            "Фон|Убрать фон|Цвет фона|Градиент|Тень|Скрыть лица и текст",
            "Разметка|Подписать|QR-код|Распознать текст|Удалить метаданные",
            "Собрать|Коллаж|Вертикально|Горизонтально|Создать PDF",
            "Эффекты|Чёрно-белое|Негатив|Сепия|Размыть|Резкость",
        ]),
        "Видео" | "Аудио" => {
            if k == "Видео" {
                rows.extend([
                    "Видео|MP4|MOV|GIF видео|WEBM|HEVC|Без звука",
                    "Кадр|Кадр в PNG|Обрезать видео|720p|1080p|Поворот видео",
                ])
            }
            rows.extend([
                "Аудио|M4A|WAV|AIFF|FLAC|MP3|AAC",
                "Монтаж|Фрагмент|Разделить|Соединить",
                "Скорость|0.5×|0.75×|1.25×|1.5×|2×",
                "Сжатие|Лимит МБ|96 kbps|128 kbps|192 kbps",
                "Звук|Тише|Громче|Нормализация|Реверс звука",
            ])
        }
        "PDF" => rows.extend([
            "Страницы|Объединить PDF|Выбрать страницы|По страницам|Повернуть PDF|Нумерация",
            "Экспорт|Страницы PNG|Страницы JPG|Текст PDF|DOCX из текста|Поиск в PDF",
            "Защита|Пароль PDF|Снять пароль",
            "Подписать",
            "Сжать PDF",
        ]),
        "Инструменты" => rows.extend([
            "Буфер",
            "Снимок|Область|Окно|Весь экран|Панель снимка",
            "Бодрствовать|1 час|3 часа|8 часов|Без срока|Остановить",
            "Система|Тёмная тема|Mission Control|Блокировка|Без звука Mac|Эмодзи|Пипетка|Фокус",
            "Музыка|Воспроизведение|Далее|Назад|Spotify ▶|Spotify →|Spotify ←",
            "Полка",
            "Открыть",
            "Разобрать папку",
        ]),
        "Приложение" => rows.push("Удаление"),
        "Папка" => rows.push("Разобрать папку"),
        _ => rows.push("Документ|PDF через Office|DOCX|XLSX|ODT|ODS|HTML|TXT|RTF|CSV"),
    }
    if k != "Инструменты" {
        rows.push("Файл|Полка|AirDrop|Копировать в|Переместить в|Дубликат|Переименовать|Путь|Имя|Терминал|ZIP|Сведения|Просмотр|В Finder")
    }
    rows.join("\n")
}
fn run(c: &mut Command) -> Result<String> {
    #[cfg(windows)]
    {
        use std::os::windows::process::CommandExt;
        c.creation_flags(0x08000000);
    }
    let out = c
        .output()
        .map_err(|e| format!("{}: {e}", c.get_program().to_string_lossy()))?;
    if !out.status.success() {
        return Err(String::from_utf8_lossy(&out.stderr)
            .chars()
            .rev()
            .take(600)
            .collect::<String>()
            .chars()
            .rev()
            .collect::<String>()
            .into());
    }
    Ok(String::from_utf8_lossy(&out.stdout).trim().into())
}
fn number(s: &str) -> Result<f64> {
    let n = s.parse::<f64>()?;
    if n.is_finite() && n >= 0. {
        Ok(n)
    } else {
        Err("Неверное число".into())
    }
}
fn duration(path: &Path) -> Result<f64> {
    let seconds = run(Command::new("ffprobe")
        .args([
            "-v",
            "error",
            "-show_entries",
            "format=duration",
            "-of",
            "csv=p=0",
        ])
        .arg(path))?;
    let d = number(&seconds)?;
    if d <= 0.0 {
        return Err("Нет длительности".into());
    }
    Ok(d)
}
fn output_seconds(action: &str, value: &str, seconds: f64) -> Option<f64> {
    match action {
        "Кадр в PNG" => None,
        "Фрагмент" => {
            let (start, len) = value.split_once(' ')?;
            Some((seconds - number(start).ok()?).min(number(len).ok()?))
        }
        _ if action.ends_with('×') => Some(seconds / number(action.trim_end_matches('×')).ok()?),
        _ => Some(seconds),
    }
    .filter(|n| n.is_finite() && *n > 0.0)
}
fn process(a: &str, v: &str, files: &[PathBuf], dir: &Path) -> Result<()> {
    let p = &files[0];
    let video = kind(p) == "Видео";
    let mut ext = a.to_lowercase();
    let mut c = Command::new("magick");
    c.arg(p);
    let mut args = String::new();
    match a {
        "JPG" | "PNG" | "HEIC" | "WEBP" | "TIFF" | "BMP" | "AVIF" | "GIF" => {}
        "DOCX" | "XLSX" | "ODT" | "ODS" | "HTML" | "TXT" | "RTF" | "CSV" | "PDF через Office" =>
        {
            if a.starts_with("PDF") {
                ext = "pdf".into()
            }
            let profile = dir.canonicalize()?.join(".office");
            #[cfg(not(target_os = "macos"))]
            let profile_url = url::Url::from_directory_path(&profile)
                .map_err(|_| "Путь профиля Office")?
                .to_string();
            #[cfg(target_os = "macos")]
            let encoded = profile
                .to_string_lossy()
                .as_bytes()
                .iter()
                .map(|b| {
                    if b.is_ascii_alphanumeric() || *b == b'/' {
                        (*b as char).to_string()
                    } else {
                        format!("%{b:02X}")
                    }
                })
                .collect::<String>();
            #[cfg(target_os = "macos")]
            let profile_url = format!("file://{encoded}");
            let office = if cfg!(target_os = "macos") {
                "/Applications/LibreOffice.app/Contents/MacOS/soffice"
            } else if cfg!(windows)
                && Path::new(r"C:\Program Files\LibreOffice\program\soffice.com").exists()
            {
                r"C:\Program Files\LibreOffice\program\soffice.com"
            } else {
                "soffice"
            };
            run(Command::new(office)
                .arg(format!("-env:UserInstallation={profile_url}"))
                .args(["--headless", "--convert-to", &ext, "--outdir"])
                .arg(dir)
                .arg(p))?;
            if profile.exists() {
                fs::remove_dir_all(profile)?;
            }
            if fs::read_dir(dir)?.next().is_none() {
                return Err("LibreOffice не смог преобразовать файл".into());
            }
            return Ok(());
        }
        #[cfg(not(target_os = "macos"))]
        "Объединить PDF"
        | "Выбрать страницы"
        | "Повернуть PDF"
        | "По страницам"
        | "Сжать PDF"
        | "Текст PDF"
        | "Страницы PNG"
        | "Страницы JPG" => {
            let mut cmd = Command::new("qpdf");
            let output = dir.join("result.pdf");
            match a {
                "Объединить PDF" => {
                    cmd.args(["--empty", "--pages"])
                        .args(files)
                        .arg("--")
                        .arg(output);
                }
                "Выбрать страницы" => {
                    if v.is_empty()
                        || !v
                            .chars()
                            .all(|x| x.is_ascii_digit() || x == ',' || x == '-')
                    {
                        return Err("Номера страниц через запятую".into());
                    }
                    cmd.arg(p).args(["--pages", ".", v, "--"]).arg(output);
                }
                "Повернуть PDF" => {
                    cmd.arg(p).arg("--rotate=+90").arg(output);
                }
                "По страницам" => {
                    cmd.arg(p).arg("--split-pages").arg(output);
                }
                "Сжать PDF" => {
                    cmd.arg(p)
                        .args([
                            "--compress-streams=y",
                            "--recompress-flate",
                            "--object-streams=generate",
                        ])
                        .arg(output);
                }
                "Текст PDF" => {
                    cmd = Command::new("pdftotext");
                    cmd.arg(p).arg(dir.join("result.txt"));
                }
                _ => {
                    cmd = Command::new("pdftoppm");
                    cmd.arg(if a.ends_with("PNG") { "-png" } else { "-jpeg" })
                        .arg(p)
                        .arg(dir.join("page"));
                }
            }
            run(&mut cmd)?;
            return Ok(());
        }
        "ZIP" => {
            let archive = dir.canonicalize()?.join("archive.zip");
            let mut used = std::collections::HashSet::new();
            for input in files {
                let name = input.file_name().ok_or("Нет имени")?;
                if !used.insert(name) {
                    return Err("Совпадающие имена в архиве".into());
                }
                #[cfg(windows)]
                run(Command::new("7z")
                    .current_dir(input.parent().ok_or("Нет папки")?)
                    .args(["a", "-tzip"])
                    .arg(&archive)
                    .arg("--")
                    .arg(Path::new(".").join(name)))?;
                #[cfg(not(windows))]
                run(Command::new("zip")
                    .current_dir(input.parent().ok_or("Нет папки")?)
                    .args(["-r", "-y"])
                    .arg(&archive)
                    .arg("--")
                    .arg(name))?;
            }
            return Ok(());
        }
        _ if kind(p) == "Фото" => {
            ext = "png".into();
            args = match a {

"Сжать JPG"=>{ext="jpg".into();format!("-strip -quality {}",number(v)?)},
"Ширина"=>format!("-resize {}x",number(v)?),"Высота"=>format!("-resize x{}",number(v)?),"Масштаб"=>format!("-resize {}%",number(v)?),
"Миниатюра"=>"-thumbnail 256x256".into(),
"Квадрат"|"16×9"|"4×3"=>format!("-gravity center -crop {}+0+0 +repage",match a{"Квадрат"=>"1:1","16×9"=>"16:9",_=>"4:3"}),
"Обрезать" if v.chars().all(|x|x.is_ascii_digit()||"x+".contains(x))=>format!("-crop {v} +repage"),
"Влево"=>"-rotate -90".into(),
"Вправо"=>"-rotate 90".into(),
"Отразить"=>"-flop".into(),
"Перевернуть"=>"-flip".into(),
"Цвет фона" if v.chars().all(|x|x.is_ascii_hexdigit())=>format!("-background #{v} -alpha remove -alpha off"),
"Градиент"=>String::new(),
"Тень"=>"( +clone -background black -shadow 55x12+8+10 ) +swap -background none -layers merge +repage".into(),
"Коллаж"|"Вертикально"|"Горизонтально"=>{if a=="Коллаж"{c=Command::new("magick");c.arg("montage");if cfg!(target_os="macos"){c.args(["-font","/System/Library/Fonts/Helvetica.ttc"]);}c.args(files);"-tile 2x -geometry 800x800+4+4".into()}else{c.args(&files[1..]);if a=="Вертикально"{"-append".into()}else{"+append".into()}}},
"Удалить метаданные"=>"-strip".into(),
"Чёрно-белое"=>"-colorspace Gray".into(),
"Негатив"=>"-negate".into(),
"Сепия"=>"-sepia-tone 80%".into(),
"Размыть"=>"-blur 0x8".into(),
"Резкость"=>"-sharpen 0x2".into(),_=>return Err("Проверьте параметры".into())};
        }
        _ => {
            c = Command::new("ffmpeg");
            if env::var_os("RING_PROGRESS").is_some() && a != "Кадр в PNG" {
                let total: Result<f64> = files.iter().map(|file| duration(file)).sum();
                if let Some(d) = total.ok().and_then(|seconds| output_seconds(a, v, seconds)) {
                    println!("ring_seconds={d}");
                    c.args(["-nostats", "-progress", "pipe:1"])
                        .stdout(std::process::Stdio::inherit());
                }
            }
            c.args(["-nostdin", "-loglevel", "error", "-i"]).arg(p);
            ext = if video { "mp4" } else { "m4a" }.into();
            args = match a {
                "MP4" | "MOV" | "WEBM" | "M4A" | "WAV" | "AIFF" | "FLAC" | "MP3" | "AAC" => {
                    ext = a.to_lowercase();
                    if matches!(a, "MP4" | "MOV" | "WEBM") {
                        String::new()
                    } else {
                        "-vn".into()
                    }
                }
                "GIF видео" => {
                    ext = "gif".into();
                    "-vf fps=12,scale=640:-1".into()
                }
                "HEVC" if cfg!(target_os = "macos") => "-c:v hevc_videotoolbox -tag:v hvc1".into(),
                "HEVC" => "-c:v libx265 -tag:v hvc1".into(),
                "Без звука" => "-an".into(),
                "Кадр в PNG" => {
                    ext = "png".into();
                    format!("-ss {} -frames:v 1", number(v)?)
                }
                "Обрезать видео" if v.chars().all(|x| x.is_ascii_digit() || x == ':') =>
                {
                    format!("-vf crop={v}")
                }
                "720p" | "1080p" => format!("-vf scale=-2:{}", a.trim_end_matches('p')),
                "Поворот видео" => "-vf transpose=1".into(),
                "Фрагмент" => {
                    let (s, t) = v.split_once(' ').ok_or("Начало и длительность")?;
                    format!("-ss {} -t {}", number(s)?, number(t)?)
                }
                "Разделить" => {
                    ext = format!("%03d.{ext}");
                    let t = number(v)?;
                    format!(
                        "-f segment -segment_time {t} -reset_timestamps 1 {}",
                        if video {
                            format!("-force_key_frames expr:gte(t,n_forced*{t})")
                        } else {
                            String::new()
                        }
                    )
                }
                "Соединить" => {
                    for f in &files[1..] {
                        c.arg("-i").arg(f);
                    }
                    let n = files.len();
                    let streams = if video {
                        let mut tracks = Vec::new();
                        for input in files {
                            tracks.push(
                                !run(Command::new("ffprobe")
                                    .args([
                                        "-v",
                                        "error",
                                        "-select_streams",
                                        "a:0",
                                        "-show_entries",
                                        "stream=index",
                                        "-of",
                                        "csv=p=0",
                                    ])
                                    .arg(input))?
                                .is_empty(),
                            );
                        }
                        if tracks.iter().any(|t| *t != tracks[0]) {
                            return Err(
                                "Уберите звук у всех клипов или выберите клипы со звуком".into()
                            );
                        }
                        if tracks[0] { "v=1:a=1" } else { "v=1:a=0" }
                    } else {
                        "v=0:a=1"
                    };
                    format!("-filter_complex concat=n={n}:{streams}")
                }
                "Тише" => "-af volume=0.5".into(),
                "Громче" => "-af volume=1.5".into(),
                "Нормализация" => "-af loudnorm".into(),
                "Реверс звука" => "-af areverse".into(),
                "Лимит МБ" => {
                    let d = duration(p)?;
                    let b = (number(v)? * 7900. / d) as i64;
                    if video {
                        format!("-b:v {}k -b:a 96k", (b - 96).max(40))
                    } else {
                        format!("-b:a {}k", b.clamp(24, 320))
                    }
                }
                _ if a.ends_with(" kbps") => {
                    ext = "m4a".into();
                    format!("-vn -b:a {}k", number(&a[..a.len() - 5])?)
                }
                _ if a.ends_with('×') => {
                    let t = number(a.trim_end_matches('×'))?;
                    format!(
                        "{} -af atempo={t}",
                        if video {
                            format!("-vf setpts=PTS/{t}")
                        } else {
                            String::new()
                        }
                    )
                }
                _ => return Err("Неизвестная операция".into()),
            };
        }
    }
    if a == "Градиент" {
        c.args([
            "(",
            "+clone",
            "-alpha",
            "off",
            "-sparse-color",
            "Barycentric",
            "0,0,#a5e8d5 0,1000,#7375da",
            ")",
            "+swap",
            "-compose",
            "over",
            "-composite",
        ]);
    } else {
        c.args(args.split_whitespace());
    }
    run(c.arg(dir.join(format!("result.{ext}"))))?;
    Ok(())
}
fn main() -> Result<()> {
    let result = dispatch();
    #[cfg(not(target_os = "macos"))]
    if let Err(ref e) = result {
        eprintln!("{e}");
    }
    result
}
fn dispatch() -> Result<()> {
    let mut it = env::args().skip(1);
    match it.next().as_deref() {
        Some("classify") => {
            for f in it {
                println!("{}", kind(Path::new(&f)));
            }
        }
        Some("menu") => println!("{}", menu(&it.map(PathBuf::from).collect::<Vec<_>>())),
        Some("run") => {
            let a = it.next().ok_or("action")?;
            let v = it.next().ok_or("value")?;
            let dir = PathBuf::from(it.next().ok_or("dir")?);
            let files: Vec<_> = it.map(PathBuf::from).collect();
            if files.is_empty() || fs::read_dir(&dir)?.next().is_some() {
                return Err("Нужны файлы и пустой каталог".into());
            }
            process(&a, &v, &files, &dir)?
        }
        #[cfg(not(target_os = "macos"))]
        _ => desktop::launch()?,
        #[cfg(target_os = "macos")]
        _ => {
            let status = Command::new("bash").arg("build.sh").arg("open").status()?;
            if !status.success() {
                return Err("Ошибка сборки".into());
            }
        }
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn progress_duration() {
        assert_eq!(output_seconds("2×", "", 120.), Some(60.));
        assert_eq!(output_seconds("Фрагмент", "90 80", 120.), Some(30.));
        assert_eq!(output_seconds("Фрагмент", "150 10", 120.), None);
        assert_eq!(output_seconds("Кадр в PNG", "0", 120.), None);
    }
    #[test]
    fn selection() {
        for (file, expected) in [
            ("a.HEIC", "Фото"),
            ("a.pdf", "PDF"),
            ("a.WAV", "Аудио"),
            ("v.mp4", "Видео"),
            ("x.docx", "Файлы"),
            ("X.app", "Приложение"),
        ] {
            let s = menu(&[file.into()]);
            assert_eq!(s.lines().next(), Some(expected));
            assert!(s.lines().count() <= 9);
        }
        assert!(menu(&[]).starts_with("Инструменты\n"));
        assert!(menu(&["a.png".into(), "b.pdf".into()]).starts_with("Файлы\n"));
    }
    #[test]
    fn invalid_numbers() {
        for v in ["-1", "NaN", "inf", "1 -i /tmp/a", ""] {
            assert!(number(v).is_err());
        }
    }
    #[test]
    #[cfg(not(windows))]
    fn nested_zip() -> Result<()> {
        let dir = env::temp_dir().join(format!("ring-test-{}", std::process::id()));
        fs::create_dir(&dir)?;
        let out = dir.join("out");
        fs::create_dir(&out)?;
        fs::create_dir_all(dir.join("a/b"))?;
        fs::write(dir.join("a/b/test.txt"), "abc")?;
        process("ZIP", "", &[dir.join("a")], &out)?;
        let list = run(Command::new("unzip")
            .arg("-Z1")
            .arg(out.join("archive.zip")))?;
        assert!(list.contains("a/b/test.txt"));
        fs::remove_dir_all(dir)?;
        Ok(())
    }
}
