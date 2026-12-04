## Обновление форка

Публичная ветка с календарём - `main`. Исходная версия - `v0.1.0-beta.1`

В готовой рабочей копии `upstream` уже настроен. При первом клонировании добавь оригинальный репозиторий

```powershell
git clone https://github.com/DavidWarcraft/flectar-mail-fork.git
cd flectar-mail-fork
git remote add upstream https://github.com/flectar/mail.git
```

Возьми номер следующего тега со страницы релизов. Команды ниже используют `v0.1.0-beta.2` как пример. Запускай их из чистой рабочей ветки. При конфликте разреши его перед сборкой

```powershell
$release = 'v0.1.0-beta.2'
git fetch upstream "refs/tags/${release}:refs/tags/${release}"
git merge --no-edit $release
cargo test --locked -p flectar-mail-core --lib scheduler::meeting_reminders
cargo build --locked --no-default-features --features remote-content,gpu-renderer --bin flectar-mail
```

На Windows x64 запускай собранный `target/debug/flectar-mail.exe`. Сборка использует текущий профиль Flectar Mail, включая аккаунты, календарь и записи в диспетчере учётных данных Windows. Запускай её под тем же пользователем Windows после полного выхода из оригинала, включая значок в трее

Системные напоминания требуют запущенного приложения, в том числе в трее. Настройки находятся в "Уведомлениях". Свой звук можно выбрать из MP3 и WAV и прослушать перед использованием. URL в поле "Место" открывается нажатием прямо на него

Для просмотра PDF-вложений положи PDFium рядом с exe. Скрипт оригинального проекта скачивает закреплённую версию и проверяет её контрольную сумму

```powershell
python scripts/stage-pdfium.py win-x64 target/debug
```

[Релизы оригинала](https://github.com/flectar/mail/releases) · [Инструкция по сборке](install.md)
