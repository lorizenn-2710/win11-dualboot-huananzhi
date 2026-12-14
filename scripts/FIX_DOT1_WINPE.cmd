@echo off
title Astrix - Fix Win11 25H2 Dot-1 Freeze & Boot Loop (HUANANZHI B760M-D4)
echo ======================================================================
echo   FIX TREO 1 CHAM TRANG & BOOT LOOP WINDOWS 11 (VBS / HVCI / HMB / BCD)
echo ======================================================================
echo.

set WINDRV=
for %%D in (C D E F G H I J K L M N O P Q R S T U V W Y Z) do (
    if exist "%%D:\Windows\System32\ntoskrnl.exe" (
        if not "%%D"=="X" set WINDRV=%%D:
    )
)

if "%WINDRV%"=="" (
    echo [!] Khong tim thay o chua Windows 11!
    pause
    exit /b 1
)
echo [OK] Tim thay Windows 11 tai o: %WINDRV%

set DP=%TEMP%\mount_efi.txt
(
    echo select disk 0
    echo select partition 1
    echo assign letter=S
) > "%DP%"
diskpart /s "%DP%" >nul 2>&1

if not exist "S:\EFI\Microsoft\Boot\BCD" (
    echo [!] Khong tim thay S:\EFI\Microsoft\Boot\BCD!
    pause
    exit /b 1
)
echo [OK] Da gan phan vung EFI 100MB vao S:

echo.
echo [1/2] Sua BCD bang bcdedit (tat Hypervisor/VBS + tat x2APIC + bat log driver + chan loop)...
bcdedit /store S:\EFI\Microsoft\Boot\BCD /set {default} hypervisorlaunchtype off
bcdedit /store S:\EFI\Microsoft\Boot\BCD /set {default} x2apicpolicy disable
bcdedit /store S:\EFI\Microsoft\Boot\BCD /set {default} sos on
bcdedit /store S:\EFI\Microsoft\Boot\BCD /set {default} bootlog yes
bcdedit /store S:\EFI\Microsoft\Boot\BCD /set {default} recoveryenabled no
bcdedit /store S:\EFI\Microsoft\Boot\BCD /set {default} bootstatuspolicy ignoreallfailures

echo.
echo --- BCD {default} SAU KHI SUA ---
bcdedit /store S:\EFI\Microsoft\Boot\BCD /enum {default}

echo.
echo [2/2] Sua Registry SYSTEM cua Windows 11 (tat VBS/HVCI, tat AutoReboot BSOD, tat HMB)...
reg load HKLM\OFFSYS "%WINDRV%\Windows\System32\config\SYSTEM"
if errorlevel 1 (
    echo [!] Loi reg load HKLM\OFFSYS!
    pause
    exit /b 1
)

reg add "HKLM\OFFSYS\ControlSet001\Control\DeviceGuard" /v EnableVirtualizationBasedSecurity /t REG_DWORD /d 0 /f
reg add "HKLM\OFFSYS\ControlSet001\Control\DeviceGuard" /v RequireMicrosoftSignedBootChain /t REG_DWORD /d 0 /f
reg add "HKLM\OFFSYS\ControlSet001\Control\DeviceGuard" /v HyperVVirtualizationBasedSecurityOptout /t REG_DWORD /d 1 /f
reg add "HKLM\OFFSYS\ControlSet001\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity" /v Enabled /t REG_DWORD /d 0 /f
reg add "HKLM\OFFSYS\ControlSet001\Control\CrashControl" /v AutoReboot /t REG_DWORD /d 0 /f
reg add "HKLM\OFFSYS\ControlSet001\Control\CrashControl" /v CrashDumpEnabled /t REG_DWORD /d 3 /f
reg add "HKLM\OFFSYS\ControlSet001\Control\StorPort" /v HmbAllocationPolicy /t REG_DWORD /d 0 /f

reg unload HKLM\OFFSYS

echo.
echo ======================================================================
echo [OK] HOAN TAT SUA BCD + REGISTRY WINDOWS 11!
echo BUOC TIEP THEO:
echo   1. Go lenh: wpeutil reboot
echo   2. Vao BIOS (DEL) -> Chipset -> System Agent (SA) Configuration:
echo        - VT-d = Disabled
echo        - (Neu thay muc CPU C-States o Advanced -> CPU Config: dat Disabled)
echo      Luu BIOS (F4 / F10).
echo   3. Rut tam bang ve VEIKK / USB thua (chi giu phim + chuot).
echo   4. Bam F11 (hoac F7) -> chon: Windows Boot Manager!
echo ======================================================================
pause
