@echo off
REM Host helper: control duo-wc on the phone over SSH (Windows).
REM Usage:
REM   host-duo-wc.bat start
REM   host-duo-wc.bat status
REM   host-duo-wc.bat restore
REM   host-duo-wc.bat touch-check
REM   host-duo-wc.bat deploy

setlocal
set KEY=D:\CODE\DUO\Linux\keys\duo_bench_ed25519
set HOST=169.254.66.1
set ALT=10.66.0.1
set SSH=ssh -i "%KEY%" -o StrictHostKeyChecking=no -o UserKnownHostsFile=NUL -o ConnectTimeout=8
set SCP=scp -i "%KEY%" -o StrictHostKeyChecking=no -o UserKnownHostsFile=NUL -o ConnectTimeout=8
set ROOT=D:\CODE\DUO\Linux\OpenDuo\devices\surface-duo
set CMD=%~1
if "%CMD%"=="" set CMD=status

REM pick host
%SSH% root@%HOST% "echo ok" >NUL 2>&1
if errorlevel 1 (
  set HOST=%ALT%
  %SSH% root@%HOST% "echo ok" >NUL 2>&1
  if errorlevel 1 (
    echo Phone SSH not reachable on 169.254.66.1 or 10.66.0.1
    echo Boot with D:\CODE\DUO\Linux\boot-duo-debian.bat first.
    exit /b 1
  )
)
echo Using %HOST%

if /I "%CMD%"=="deploy" goto deploy
if /I "%CMD%"=="start-shell" goto start_shell
if /I "%CMD%"=="shell" goto start_shell
if /I "%CMD%"=="start" goto start_shell
if /I "%CMD%"=="stop" goto restore
if /I "%CMD%"=="restore" goto restore
if /I "%CMD%"=="status" goto remote
if /I "%CMD%"=="touch-check" goto remote
if /I "%CMD%"=="power-fix" goto remote
echo Unknown command: %CMD%
echo Use: start-shell restore status touch-check power-fix deploy
exit /b 2

:start_shell
echo Starting OpenDuo shell on %HOST% ...
ssh -i "%KEY%" -o StrictHostKeyChecking=no -o UserKnownHostsFile=NUL -o ConnectTimeout=20 root@%HOST% "bash /opt/duo/bin/openduo-start"
exit /b %ERRORLEVEL%

:restore
echo Restoring Plasma on %HOST% ...
ssh -i "%KEY%" -o StrictHostKeyChecking=no -o UserKnownHostsFile=NUL -o ConnectTimeout=20 root@%HOST% "bash /opt/duo/bin/openduo-stop 2>/dev/null || (systemctl stop duo-wc-m1; pkill -9 -x duo-wc; systemctl start sddm; echo RESTORE_OK)"
exit /b %ERRORLEVEL%

:deploy
%SSH% root@%HOST% "mkdir -p /opt/duo/bin /etc/duo-wc /var/log/duo"
%SCP% "%ROOT%\out\duo-wc" root@%HOST%:/opt/duo/bin/duo-wc
%SCP% "%ROOT%\duo-wc.conf" root@%HOST%:/etc/duo-wc/duo-wc.conf
%SCP% "%ROOT%\..\compositor\duo-wc\dist\duoctl" root@%HOST%:/opt/duo/bin/duoctl
%SCP% "%ROOT%\scripts\duo-wc-ctl.sh" root@%HOST%:/opt/duo/bin/duo-wc-ctl.sh
%SSH% root@%HOST% "chmod 755 /opt/duo/bin/duo-wc /opt/duo/bin/duoctl /opt/duo/bin/duo-wc-ctl.sh; sed -i 's/\r$//' /opt/duo/bin/duoctl /opt/duo/bin/duo-wc-ctl.sh /etc/duo-wc/duo-wc.conf; apt-get -y -q install libseat1 >/dev/null; ldd /opt/duo/bin/duo-wc | grep -i 'not found' || echo LDD_OK; ls -lh /opt/duo/bin/duo-wc"
echo DEPLOY_OK
exit /b 0

:remote
%SSH% root@%HOST% "bash /opt/duo/bin/duo-wc-ctl.sh %CMD% %~2"
exit /b %ERRORLEVEL%
