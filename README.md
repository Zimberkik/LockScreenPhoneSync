# LockScreenPhoneSync

> Синхронизирует обои экрана блокировки Windows с spacedesk-монитором телефона.

Для **VoidVolker LockScreen**: скрипт находит телефон как второй монитор, растягивает обои под его разрешение через ffmpeg, прописывает координаты в `LogonService.exe.config` и перезапускает сервис. Плюс watchdog: если телефон подключён, экран заблокирован, а `Wallpaper.exe` умер — поднимает его обратно.

## Что делает

- Перечисляет активные мониторы через `EnumDisplayDevices` / `EnumDisplaySettings`.
- Находит `spacedesk` (телефон) и основной монитор.
- Генерирует `lockwp_phone.jpg` ровно под разрешение телефона — `scale=W:H:flags=lanczos`, без полей и обрезки.
- Обновляет в конфиге сервиса `App.Arguments Phone` (телефон) и `App.Arguments Monitor8` (основной монитор).
- Перезапускает `LogonService`, если конфиг изменился.
- Watchdog: при заблокированном экране и живом телефоне проверяет, что `Wallpaper.exe` не сдох, и перезапускает.
- Лог — `sync-lockwp.log`, защита от параллельного запуска — `sync-lockwp.lock`.

## Требования

- Windows 10 / 11
- Установленный **VoidVolker LockScreen** (сервис `LogonService`)
- **spacedesk** на телефоне и ПК (телефон виден как монитор)
- **ffmpeg** — по умолчанию `C:\ffmpeg\bin\ffmpeg.exe`

## Настройка

В начале `sync-lockwp.ps1`:

```powershell
$root = 'C:\ProgramData\VoidVolker\LockScreen'
$cfg  = 'C:\Program Files\VoidVolker\LockScreen\LogonService\LogonService.exe.config'
$ff   = 'C:\ffmpeg\bin\ffmpeg.exe'
$out  = Join-Path $root 'lockwp_phone.jpg'
```

Обои берутся из `settings.json` (`wallpaper`), если файла нет — `lockwp.jpg` в `$root`.

## Установка

От администратора:

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

Регистрируется задача **LockScreen Phone Sync (wallpaper)**: при входе + каждые 5 минут, запуск через `wscript.exe` (без окна консоли), `RunLevel Highest` — скрипту нужно перезапускать сервис.

Проверка:

```powershell
schtasks /Query /TN "LockScreen Phone Sync (wallpaper)" /V /FO LIST
```

## Файлы

| Файл | Что это |
|---|---|
| `sync-lockwp.ps1` | вся логика: мониторы, ffmpeg, конфиг, watchdog |
| `run-sync.vbs` | запуск PowerShell без окна консоли |
| `install.ps1` | регистрация задачи |

## Альтернатива

Если не нужен весь стек VoidVolker — посмотри **[ZimLock](https://github.com/Zimberkik/ZimLock)**: один exe на все мониторы, без ffmpeg и правки конфига сервиса.

## Лицензия

MIT — делай что хочешь, только сохрани копирайт. См. [LICENSE](LICENSE).

---

Часть коллекции **ZimSoft** → [все проекты](https://github.com/Zimberkik)
