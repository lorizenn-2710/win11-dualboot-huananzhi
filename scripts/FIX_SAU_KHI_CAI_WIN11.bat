@echo off
title Astrix - Fix Windows 11 25H2 Dual-Boot + Crucial P3 Plus HMB
echo ======================================================================
echo   FIX SAU KHI CAI WINDOWS 11 (DUAL-BOOT UBUNTU + CRUCIAL P3 PLUS)
echo ======================================================================
echo.

net session >nul 2>&1
if %errorlevel% neq 0 (
    echo [!] Hay chuot phai vao file nay va chon "Run as administrator"!
    pause
    exit /b 1
)

echo [1/4] Tat Fast Startup / Hibernation (tranh khoa o NTFS 'luu file' khi sang Ubuntu)...
powercfg /h off

echo [2/4] Dong bo dong ho RTC chuan UTC voi Ubuntu (khong bi lech 7 tieng)...
reg add "HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\TimeZoneInformation" /v RealTimeIsUniversal /t REG_DWORD /d 1 /f

echo [3/4] Gioi han HMB an toan (=2) cho SSD Crucial P3 Plus (DRAM-less) tren Win 11 25H2...
reg add "HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\StorPort" /v HmbAllocationPolicy /t REG_DWORD /d 2 /f

echo [4/4] Tat dong chu debug boot (sos/bootlog), GIU NGUYEN hypervisorlaunchtype off + x2apicpolicy disable...
bcdedit /deletevalue {current} sos >nul 2>&1
bcdedit /set {current} bootlog no >nul 2>&1
bcdedit /set {current} hypervisorlaunchtype off >nul 2>&1
bcdedit /set {current} x2apicpolicy disable >nul 2>&1

echo.
echo ======================================================================
echo [OK] DA FIX XONG 4 MUC QUAN TRONG!
echo Buoc tiep theo:
echo   1. Chay Windows Update de cap nhat microcode Intel i5-14400F va driver.
echo   2. Cai driver NVIDIA RTX 3060 + cam lai va cai driver bang ve VEIKK VK640.
echo   3. Win + R -> msconfig -> tab Boot -> xoa dong Windows 11 thua (neu co).
echo   4. Reboot -> bam F11/F7 -> chon Ubuntu -> chay:
echo        sudo bash /home/phuc/fix_grub_dualboot.sh
echo ======================================================================
pause
