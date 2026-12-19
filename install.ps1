# LockScreenPhoneSync - регистрация задачи "LockScreen Phone Sync (wallpaper)"
# Запуск: при логоне + каждые 5 минут. Скрипт сам проверяет, подключён ли телефон.
# Снос: Unregister-ScheduledTask -TaskName 'LockScreen Phone Sync (wallpaper)' -Confirm:$false

$ErrorActionPreference = 'Stop'

$dir = Split-Path -Parent $MyInvocation.MyCommand.Path
$vbs = Join-Path $dir 'run-sync.vbs'
if (-not (Test-Path $vbs)) { throw "Нет файла обёртки: $vbs" }

$taskName = 'LockScreen Phone Sync (wallpaper)'
$user     = "$env:USERDOMAIN\$env:USERNAME"

Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction SilentlyContinue

# wscript + VBS: окно консоли не создаётся вообще.
$action = New-ScheduledTaskAction -Execute 'wscript.exe' -Argument "`"$vbs`""

$logon = New-ScheduledTaskTrigger -AtLogOn -User $user
$every = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Minutes 5)

$settings = New-ScheduledTaskSettingsSet -Hidden -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
    -ExecutionTimeLimit (New-TimeSpan -Minutes 5) -MultipleInstances IgnoreNew -StartWhenAvailable

# Скрипт перезапускает LogonService - нужны права администратора.
$principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Highest

Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $logon,$every `
    -Settings $settings -Principal $principal `
    -Description 'Синхронизирует обои экрана блокировки с spacedesk-монитором телефона' | Out-Null

Write-Host "OK: задача '$taskName' зарегистрирована."
Write-Host "Проверка: schtasks /Query /TN `"$taskName`" /V /FO LIST"
