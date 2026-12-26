@echo off
title Implantacao Windows 11 Pro (DISM + Diskpart)
color 0A

:: ============================================================================
:: CONFIGURACOES - AJUSTE CONFORME SEU AMBIENTE
:: ============================================================================
set "IMG_PATH=D:\Imagens\Win11Pro.wim"
set "INDEX=1"
set "DRIVE_LOG=X:\DeployLog.txt"

echo Iniciando implantacao em %DATE% %TIME% > "%DRIVE_LOG%"

if not exist "%IMG_PATH%" (
    echo [ERRO] Imagem nao encontrada em: %IMG_PATH%
    echo [ERRO] Imagem nao encontrada em: %IMG_PATH% >> "%DRIVE_LOG%"
    pause
    exit /b 1
)

:: ============================================================================
:: 1. PARTICIONAMENTO UEFI / GPT (FUNCIONA PARA 512GB E 1TB)
:: ============================================================================
echo Preparando Disco 0 (GPT/UEFI)...
(
    echo select disk 0
    echo clean
    echo convert gpt
    echo create partition efi size=260
    echo format quick fs=fat32 label="System"
    echo assign letter=S
    echo create partition msr size=16
    echo create partition primary
    echo shrink minimum=650
    echo format quick fs=ntfs label="Windows"
    echo assign letter=W
    echo create partition primary
    echo format quick fs=ntfs label="Recovery"
    echo assign letter=R
    echo gpt attributes=0x8000000000000001
    echo list volume
) > X:\diskpart_win11.txt

diskpart /s X:\diskpart_win11.txt >> "%DRIVE_LOG%"
if errorlevel 1 (
    echo [ERRO] Falha no Diskpart. Verifique %DRIVE_LOG%
    pause
    exit /b 1
)

:: ============================================================================
:: 2. APLICACAO DA IMAGEM COM DISM
:: ============================================================================
echo Aplicando imagem %IMG_PATH% (Indice %INDEX%) em W:\...
dism /Apply-Image /ImageFile:"%IMG_PATH%" /Index:%INDEX% /ApplyDir:W:\ /LogPath:X:\dism_apply.log
if errorlevel 1 (
    echo [ERRO] Falha ao aplicar imagem. Verifique X:\dism_apply.log
    pause
    exit /b 1
)

:: ============================================================================
:: 3. CONFIGURACAO DE BOOT E WINRE
:: ============================================================================
echo Configurando arquivos de inicializacao UEFI...
bcdboot W:\Windows /s S: /f UEFI >> "%DRIVE_LOG%"
if errorlevel 1 (
    echo [ERRO] Falha no bcdboot.
    pause
    exit /b 1
)

echo Configurando ambiente de recuperacao (WinRE)...
if exist W:\Windows\System32\Recovery\Winre.wim (
    md R:\Recovery\WindowsRE >nul 2>&1
    copy W:\Windows\System32\Recovery\Winre.wim R:\Recovery\WindowsRE\Winre.wim >> "%DRIVE_LOG%"
    W:\Windows\System32\Reagentc /setreimage /path R:\Recovery\WindowsRE /target W:\Windows >> "%DRIVE_LOG%"
)

:: ============================================================================
:: 4. INJECAO OPCIONAL DE DRIVERS (SE HOUVER PASTA)
:: ============================================================================
if exist D:\Drivers\Win11\ (
    echo Instalando drivers da pasta D:\Drivers\Win11\...
    dism /Image:W:\ /Add-Driver /Driver:D:\Drivers\Win11\ /Recurse /LogPath:X:\dism_drivers.log
)

echo.
echo ============================================================================
echo IMPLANTACAO CONCLUIDA COM SUCESSO!
echo Remova a midia/pendrive se necessario e reinicie o notebook.
echo ============================================================================
pause
exit /b 0