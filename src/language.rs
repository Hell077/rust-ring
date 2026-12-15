use std::{collections::HashMap, sync::LazyLock};
static CATALOG: LazyLock<HashMap<&str, [&str; 2]>> = LazyLock::new(|| {
    include_str!("../locales/ui.tsv")
        .lines()
        .map(|line| {
            let mut fields = line.split('\t');
            (
                fields.next().unwrap(),
                [fields.next().unwrap(), fields.next().unwrap()],
            )
        })
        .collect()
});

pub fn resolve(choice: &str, system: &str) -> &'static str {
    let locale = match choice {
        "en" | "ru" | "es" => choice,
        _ => system,
    };
    match locale
        .split(['-', '_', '.', '@'])
        .next()
        .unwrap_or("")
        .to_ascii_lowercase()
        .as_str()
    {
        "ru" => "ru",
        "es" => "es",
        _ => "en",
    }
}
pub fn translate<'a>(language: &str, key: &'a str) -> &'a str {
    if language == "ru" {
        return key;
    }
    CATALOG
        .get(key)
        .map(|values| values[usize::from(language == "es")])
        .unwrap_or(key)
}
#[cfg(not(target_os = "macos"))]
mod settings {
    use super::*;
    use std::{env, fs, io, path::PathBuf};
    fn path() -> Option<PathBuf> {
        let base = if cfg!(windows) {
            env::var_os("APPDATA").map(PathBuf::from)
        } else {
            env::var_os("XDG_CONFIG_HOME")
                .map(PathBuf::from)
                .filter(|p| p.is_absolute())
                .or_else(|| env::var_os("HOME").map(|v| PathBuf::from(v).join(".config")))
        }?;
        Some(base.join("rust-ring").join("language"))
    }
    pub struct Language {
        pub choice: String,
        system: String,
    }
    impl Default for Language {
        fn default() -> Self {
            let value = path()
                .and_then(|p| fs::read_to_string(p).ok())
                .unwrap_or_default();
            let choice = match value.trim() {
                "ru" | "en" | "es" => value.trim(),
                _ => "auto",
            }
            .to_owned();
            Self {
                choice,
                system: sys_locale::get_locale().unwrap_or_default(),
            }
        }
    }
    impl Language {
        pub fn code(&self) -> &'static str {
            resolve(&self.choice, &self.system)
        }
        pub fn set(&mut self, code: &str) -> io::Result<()> {
            let file = path().ok_or_else(|| io::Error::other("Config directory unavailable"))?;
            fs::create_dir_all(file.parent().unwrap())?;
            fs::write(file, code)?;
            self.choice = code.to_string();
            Ok(())
        }
    }
}
#[cfg(not(target_os = "macos"))]
pub use settings::Language;
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn locale_and_override() {
        assert_eq!(resolve("auto", "ru_KZ.UTF-8"), "ru");
        assert_eq!(resolve("auto", "ES-mx"), "es");
        assert_eq!(resolve("ru", "en-GB"), "ru");
        assert_eq!(resolve("auto", "ja-JP"), "en");
        assert_eq!(resolve("broken", "es"), "es");
        assert_eq!(translate("es", "Буфер"), "Portapapeles");
        assert_eq!(translate("en", "IMG_100.jpg"), "IMG_100.jpg");
    }
    #[test]
    fn menu_translations() {
        for name in ["", "a.mp4", "a.wav", "a.app", "a.pdf", "a.png", "a.doc"] {
            let files = if name.is_empty() {
                vec![]
            } else {
                vec![name.into()]
            };
            for label in crate::menu(&files).split(['|', '\n']) {
                if label.chars().any(|c| ('А'..='я').contains(&c)) {
                    for l in ["en", "es"] {
                        assert_ne!(translate(l, label), label, "{l} {label}");
                    }
                }
            }
        }
        assert_eq!(
            CATALOG.len(),
            include_str!("../locales/ui.tsv").lines().count()
        );
    }
}
