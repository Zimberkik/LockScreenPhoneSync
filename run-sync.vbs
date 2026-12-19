' LockScreenPhoneSync - silent launcher for sync-lockwp.ps1
' Runs PowerShell fully hidden (no console window flash at logon).
Set fso = CreateObject("Scripting.FileSystemObject")
dir = fso.GetParentFolderName(WScript.ScriptFullName)
Set sh = CreateObject("WScript.Shell")
cmd = "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & dir & "\sync-lockwp.ps1"""
sh.Run cmd, 0, False
