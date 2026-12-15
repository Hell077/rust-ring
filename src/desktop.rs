use super::*;
use eframe::egui::*;
use std::{
    io::{BufRead, BufReader},
    process::Stdio,
    sync::mpsc::{self, Receiver, Sender},
    time::{Duration, Instant},
};

const LIME: Color32 = Color32::from_rgb(188, 241, 120);
enum Event {
    Progress(f32),
    Done(std::result::Result<PathBuf, String>),
}
struct Job {
    rx: Receiver<Event>,
    start: Instant,
    progress: f32,
}
#[derive(Default)]
struct Desktop {
    language: language::Language,
    files: Vec<PathBuf>,
    section: usize,
    action: String,
    value: String,
    job: Option<Job>,
    status: String,
    saved: Option<PathBuf>,
}

pub fn launch() -> Result<()> {
    let image = image::load_from_memory(include_bytes!("../assets/icon.png"))?
        .thumbnail(256, 256)
        .into_rgba8();
    let icon = IconData {
        width: image.width(),
        height: image.height(),
        rgba: image.into_raw(),
    };
    let options = eframe::NativeOptions {
        viewport: ViewportBuilder::default()
            .with_icon(icon)
            .with_inner_size([740., 470.])
            .with_min_inner_size([680., 440.])
            .with_drag_and_drop(true),
        ..Default::default()
    };
    eframe::run_native(
        "Rust Ring",
        options,
        Box::new(|cc| {
            cc.egui_ctx.set_visuals(Visuals::dark());
            let mut app = Desktop::default();
            app.select(env::args_os().skip(1).map(PathBuf::from).collect());
            Ok(Box::new(app))
        }),
    )?;
    Ok(())
}

fn sections(files: &[PathBuf]) -> Vec<Vec<String>> {
    let mut rows = vec![];
    if !files.is_empty() {
        for row in menu(files).lines().skip(1) {
            let mut fields = row.split('|');
            let title = fields.next().unwrap();
            if title == "Файл" {
                continue;
            }
            let mut values = vec![title.to_owned()];
            values.extend(
                fields
                    .filter(|s| {
                        !matches!(
                            *s,
                            "Убрать фон"
                                | "Скрыть лица и текст"
                                | "Подписать"
                                | "QR-код"
                                | "Распознать текст"
                                | "Создать PDF"
                                | "Нумерация"
                                | "DOCX из текста"
                                | "Поиск в PDF"
                                | "Пароль PDF"
                                | "Снять пароль"
                        )
                    })
                    .map(String::from),
            );
            if title == "Сжать PDF" {
                values.push(title.to_owned())
            }
            if values.len() > 1 {
                rows.push(values)
            }
        }
        rows.push(
            [
                "Файл",
                "ZIP",
                "Дубликат",
                "Копировать в",
                "Путь",
                "Имя",
                "Просмотр",
            ]
            .map(String::from)
            .to_vec(),
        );
    }
    rows
}
fn field(action: &str) -> Option<(&'static str, &'static str)> {
    Some(match action {
        "Ширина" | "Высота" => ("Пиксели", "1024"),
        "Масштаб" => ("Проценты", "50"),
        "Сжать JPG" => ("Качество JPEG", "75"),
        "Обрезать" => ("Ширина x высота + x + y", "800x600+0+0"),
        "Цвет фона" => ("Цвет HEX", "ffffff"),
        "Кадр в PNG" => ("Время, сек.", "0"),
        "Обрезать видео" => ("Ширина:высота:x:y", "640:480:0:0"),
        "Фрагмент" => ("Начало и длина, сек.", "0 10"),
        "Разделить" => ("Длина части, сек.", "10"),
        "Лимит МБ" => ("Размер, МБ", "10"),
        "Выбрать страницы" => ("Страницы, например 1,3-5", "1"),
        _ => return None,
    })
}
fn open(path: &Path) -> Result<()> {
    #[cfg(windows)]
    let mut cmd = Command::new("explorer.exe");
    #[cfg(not(windows))]
    let mut cmd = Command::new("xdg-open");
    cmd.arg(path).spawn()?;
    Ok(())
}
fn worker(
    files: Vec<PathBuf>,
    action: String,
    value: String,
    dest: PathBuf,
    tx: &Sender<Event>,
) -> Result<PathBuf> {
    let grouped = matches!(
        action.as_str(),
        "ZIP" | "Объединить PDF" | "Соединить" | "Коллаж" | "Вертикально" | "Горизонтально"
    );
    let n = if grouped { 1 } else { files.len() };
    let stage = tempfile::Builder::new()
        .prefix(".rust-ring-")
        .tempdir_in(&dest)?;
    let mut first = None;
    for (i, batch) in files
        .chunks(if grouped { files.len() } else { 1 })
        .enumerate()
    {
        let temp = tempfile::tempdir_in(stage.path())?;
        if matches!(action.as_str(), "Дубликат" | "Копировать в") {
            fs::copy(
                &batch[0],
                temp.path().join(batch[0].file_name().ok_or("Нет имени")?),
            )?;
        } else {
            let mut child = Command::new(env::current_exe()?);
            #[cfg(windows)]
            {
                use std::os::windows::process::CommandExt;
                child.creation_flags(0x08000000);
            }
            let errors = tempfile::tempfile()?;
            let mut child = child
                .env("RING_PROGRESS", "1")
                .args(["run", &action, &value])
                .arg(temp.path())
                .args(batch)
                .stdout(Stdio::piped())
                .stderr(errors.try_clone()?)
                .spawn()?;
            let mut duration = 0.0_f32;
            for line in BufReader::new(child.stdout.take().unwrap()).lines() {
                let line = line?;
                if let Some(s) = line.strip_prefix("ring_seconds=") {
                    duration = s.parse().unwrap_or_default()
                }
                if let Some(s) = line.strip_prefix("out_time_us=") {
                    if duration > 0.0 {
                        let t = s.parse::<f32>().unwrap_or_default() / 1e6 / duration;
                        let _ =
                            tx.send(Event::Progress((i as f32 + t.clamp(0., 0.995)) / n as f32));
                    }
                }
            }
            if !child.wait()?.success() {
                use std::io::{Read, Seek};
                let mut errors = errors;
                errors.rewind()?;
                let mut msg = String::new();
                errors.read_to_string(&mut msg)?;
                return Err(msg
                    .lines()
                    .next()
                    .unwrap_or("Ошибка обработки")
                    .to_owned()
                    .into());
            }
        }
        let mut outputs = fs::read_dir(temp.path())?.collect::<std::io::Result<Vec<_>>>()?;
        if outputs.is_empty() {
            return Err("Нет результата".into());
        }
        outputs.sort_by_key(|f| f.file_name());
        let stem = batch[0].file_stem().unwrap_or_default().to_string_lossy();
        for output in outputs {
            let source = output.path();
            let ext = source
                .extension()
                .map(|s| format!(".{}", s.to_string_lossy()))
                .unwrap_or_default();
            let suffix = if source
                .file_stem()
                .is_some_and(|s| s == "result" || s == "archive")
                || matches!(action.as_str(), "Копировать в" | "Дубликат")
            {
                String::new()
            } else {
                format!(
                    " {}",
                    source.file_stem().unwrap_or_default().to_string_lossy()
                )
            };
            for k in 1.. {
                let num = if k == 1 {
                    String::new()
                } else {
                    format!(" {k}")
                };
                let target = dest.join(format!("{stem} — Ring{suffix}{num}{ext}"));
                match fs::hard_link(&source, &target) {
                    Ok(()) => {}
                    Err(e) if e.kind() == std::io::ErrorKind::AlreadyExists => continue,
                    Err(_) => {
                        let mut file = match fs::File::create_new(&target) {
                            Ok(f) => f,
                            Err(e) if e.kind() == std::io::ErrorKind::AlreadyExists => continue,
                            Err(e) => return Err(e.into()),
                        };
                        if let Err(e) = std::io::copy(&mut fs::File::open(&source)?, &mut file) {
                            drop(file);
                            let _ = fs::remove_file(target);
                            return Err(e.into());
                        }
                    }
                }
                first.get_or_insert(target);
                break;
            }
        }
        let _ = tx.send(Event::Progress((i + 1) as f32 / n as f32));
    }
    first.ok_or("Нет результата".into())
}
impl Desktop {
    fn select(&mut self, files: Vec<PathBuf>) {
        self.files = files
            .into_iter()
            .filter(|p| p.is_file())
            .filter_map(|p| std::path::absolute(p).ok())
            .collect();
        self.section = 0;
        self.action.clear();
        self.saved = None;
        self.status.clear();
    }
    fn start(&mut self, ctx: &Context) {
        let files = self.files.clone();
        let action = self.action.clone();
        let value = self.value.clone();
        self.status.clear();
        self.saved = None;
        if action == "Путь" || action == "Имя" {
            ctx.copy_text(
                files
                    .iter()
                    .map(|p| {
                        if action == "Имя" {
                            p.file_name().unwrap_or_default().to_string_lossy()
                        } else {
                            p.to_string_lossy()
                        }
                    })
                    .collect::<Vec<_>>()
                    .join("\n"),
            );
            self.status = "Скопировано".into();
            return;
        }
        if action == "Просмотр" {
            if let Err(e) = open(&files[0]) {
                self.status = e.to_string()
            }
            return;
        }
        let dest = if action == "Копировать в" {
            let Some(dir) = rfd::FileDialog::new().pick_folder() else {
                return;
            };
            dir
        } else {
            files[0].parent().unwrap().to_owned()
        };
        let (tx, rx) = mpsc::channel();
        self.job = Some(Job {
            rx,
            start: Instant::now(),
            progress: 0.,
        });
        std::thread::spawn(move || {
            let result = worker(files, action, value, dest, &tx).map_err(|e| e.to_string());
            let _ = tx.send(Event::Done(result));
        });
    }
}
impl eframe::App for Desktop {
    fn update(&mut self, ctx: &Context, _frame: &mut eframe::Frame) {
        if let Some(job) = &mut self.job {
            ctx.request_repaint_after(Duration::from_millis(100));
            loop {
                match job.rx.try_recv() {
                    Ok(Event::Progress(p)) => job.progress = job.progress.max(p),
                    Ok(Event::Done(result)) => {
                        match result {
                            Ok(path) => {
                                self.status = "Готово".into();
                                self.saved = Some(path)
                            }
                            Err(e) => self.status = e,
                        }
                        self.job = None;
                        break;
                    }
                    Err(mpsc::TryRecvError::Empty) => break,
                    Err(_) => {
                        self.status = "Обработка прервана".into();
                        self.job = None;
                        break;
                    }
                }
            }
        }
        if self.job.is_none() {
            let dropped = ctx.input(|i| {
                i.raw
                    .dropped_files
                    .iter()
                    .filter_map(|f| f.path.clone())
                    .collect::<Vec<_>>()
            });
            if !dropped.is_empty() {
                self.select(dropped)
            }
        } else if ctx.input(|i| i.viewport().close_requested()) {
            ctx.send_viewport_cmd(ViewportCommand::CancelClose)
        }
        let locale = self.language.code();
        let tr = |s: &'static str| language::translate(locale, s);
        CentralPanel::default()
            .frame(
                Frame::new()
                    .fill(Color32::from_rgb(19, 21, 24))
                    .inner_margin(20),
            )
            .show(ctx, |ui| {
                ui.horizontal(|ui| {
                    ui.heading(RichText::new("Rust Ring").color(LIME).strong());
                    ui.with_layout(Layout::right_to_left(Align::Center), |ui| {
                        if ui
                            .add_enabled(self.job.is_none(), Button::new(tr("Выбрать файлы…")))
                            .clicked()
                        {
                            if let Some(paths) = rfd::FileDialog::new().pick_files() {
                                self.select(paths)
                            }
                        }
                        ui.menu_button(tr("Настройки"), |ui| {
                            ui.menu_button(tr("Язык"), |ui| {
                                for (code, name) in [
                                    ("auto", tr("Как в системе")),
                                    ("ru", "Русский"),
                                    ("en", "English"),
                                    ("es", "Español"),
                                ] {
                                    if ui
                                        .selectable_label(self.language.choice == code, name)
                                        .clicked()
                                    {
                                        if self.language.set(code).is_err() {
                                            self.status = "Не удалось сохранить язык".into();
                                        }
                                        ui.close_menu();
                                    }
                                }
                            });
                        });
                    });
                });
                ui.add_space(12.);
                let rows = sections(&self.files);
                ui.horizontal_top(|ui| {
                    let (rect, response) = ui.allocate_exact_size(vec2(350., 350.), Sense::click());
                    let center = rect.center();
                    let painter = ui.painter();
                    let count = rows.len().max(3);
                    let step = std::f32::consts::TAU / count as f32;
                    let axis = |i: f32| Vec2::angled(i * step - std::f32::consts::FRAC_PI_2);
                    let hover = response.hover_pos().and_then(|p| {
                        let d = p - center;
                        if !(66.0..=174.0).contains(&d.length()) {
                            return None;
                        }
                        (0..rows.len())
                            .find(|i| d.normalized().dot(axis(*i as f32)) > (step / 2.).cos())
                    });
                    if response.clicked() && self.job.is_none() {
                        if let Some(i) = hover {
                            self.section = i;
                            self.action.clear();
                            self.saved = None;
                            self.status.clear();
                        }
                    }
                    for i in 0..if rows.is_empty() { 8 } else { rows.len() } {
                        let unit = if rows.is_empty() {
                            std::f32::consts::TAU / 8.
                        } else {
                            step
                        };
                        let angle = i as f32 * unit - std::f32::consts::FRAC_PI_2;
                        let selected = if rows.is_empty() {
                            i == 1
                        } else {
                            i == self.section
                        };
                        let color = if selected {
                            LIME
                        } else if hover == Some(i) {
                            Color32::from_gray(79)
                        } else {
                            Color32::from_rgb(42, 45, 50)
                        };
                        let arc = (0..=40)
                            .map(|k| {
                                center
                                    + Vec2::angled(angle + (k as f32 / 40. - 0.5) * (unit - 0.04))
                                        * 120.
                            })
                            .collect();
                        painter.add(Shape::line(arc, Stroke::new(102_f32, color)));
                        if let Some(row) = rows.get(i) {
                            painter.text(
                                center + axis(i as f32) * 120.,
                                Align2::CENTER_CENTER,
                                language::translate(locale, &row[0]),
                                FontId::proportional(
                                    if language::translate(locale, &row[0]).chars().count() > 10 {
                                        11.
                                    } else {
                                        13.
                                    },
                                ),
                                if selected {
                                    Color32::BLACK
                                } else {
                                    Color32::WHITE
                                },
                            );
                        }
                    }
                    let label = if rows.is_empty() {
                        "Rust Ring".into()
                    } else {
                        menu(&self.files).lines().next().unwrap().to_owned()
                    };
                    painter.text(
                        center,
                        Align2::CENTER_CENTER,
                        language::translate(locale, &label),
                        FontId::proportional(16.),
                        LIME,
                    );
                    ui.add_space(14.);
                    ui.vertical(|ui| {
                        if rows.is_empty() {
                            ui.add_space(105.);
                            ui.heading(tr("Перетащите файлы сюда"));
                            ui.label(tr("Фото, видео, аудио, PDF и документы"));
                            return;
                        }
                        ui.set_max_width(ui.available_width());
                        ui.label(
                            RichText::new(format!("{}: {}", tr("Файлов"), self.files.len()))
                                .color(LIME),
                        );
                        ui.add(
                            Label::new(
                                self.files[0]
                                    .file_name()
                                    .unwrap_or_default()
                                    .to_string_lossy(),
                            )
                            .truncate(),
                        );
                        ui.add_space(10.);
                        ui.add_enabled_ui(self.job.is_none(), |ui| {
                            ui.horizontal_wrapped(|ui| {
                                for choice in &rows[self.section][1..] {
                                    if ui
                                        .selectable_label(
                                            self.action == *choice,
                                            language::translate(locale, choice),
                                        )
                                        .clicked()
                                    {
                                        self.action = choice.clone();
                                        self.value = field(choice)
                                            .map(|v| v.1.to_string())
                                            .unwrap_or_default();
                                        self.saved = None;
                                        self.status.clear();
                                    }
                                }
                            });
                            if let Some((hint, _)) = field(&self.action) {
                                ui.label(language::translate(locale, hint));
                                ui.text_edit_singleline(&mut self.value);
                            }
                            ui.add_space(10.);
                            if !self.action.is_empty()
                                && ui
                                    .add(
                                        Button::new(
                                            RichText::new(tr("Выполнить")).color(Color32::BLACK),
                                        )
                                        .fill(LIME)
                                        .min_size(vec2(120., 32.)),
                                    )
                                    .clicked()
                            {
                                self.start(ctx)
                            }
                        });
                        if let Some(j) = &self.job {
                            let t = j.start.elapsed().as_secs_f32();
                            if j.progress > 0. {
                                ui.add(ProgressBar::new(j.progress).show_percentage());
                                ui.label(format!(
                                    "{} ≈ {:.0} {}",
                                    tr("Осталось"),
                                    t * (1. - j.progress) / j.progress,
                                    tr("с")
                                ));
                            } else {
                                ui.spinner();
                                ui.label(format!("{} {:.0} {}", tr("Прошло"), t, tr("с")));
                            }
                        }
                        ui.label(language::translate(locale, &self.status));
                        if let Some(path) = &self.saved {
                            if ui.button(tr("Показать папку")).clicked() {
                                let _ = open(path.parent().unwrap());
                            }
                        }
                    });
                });
            });
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn desktop_menu_only_contains_portable_actions() {
        let rows = sections(&["test.pdf".into()]);
        assert!(rows.iter().flatten().any(|s| s == "Объединить PDF"));
        assert!(
            !rows
                .iter()
                .flatten()
                .any(|s| s == "AirDrop" || s == "Подписать")
        );
    }
    #[test]
    fn duplicate_preserves_existing_outputs() -> Result<()> {
        let folder = tempfile::tempdir()?;
        let file = folder.path().join("file.txt");
        fs::write(&file, b"original")?;
        let (tx, _) = mpsc::channel();
        let duplicate = || {
            worker(
                vec![file.clone()],
                "Дубликат".into(),
                String::new(),
                folder.path().to_owned(),
                &tx,
            )
        };
        let first = duplicate()?;
        let second = duplicate()?;
        assert_ne!(first, second);
        assert_eq!(fs::read(second)?, b"original");
        assert_eq!(fs::read(file)?, b"original");
        Ok(())
    }
}
