@echo off
title Paradise 3D - Prototipo da vila
rem Abre so a cena de teste 3D (jogo3d/teste_vila.tscn). O jogo 2D nao muda.
rem Heroi do Tripo e animacoes do Mixamo vem de Downloads\Paradise3D (pasta fora do Git).
set GODOT=%~dp0.tools\godot-4.6.3\Godot_v4.6.3-stable_win64_console.exe
if not exist "%GODOT%" (
  echo Godot 4.6.3 nao encontrado em %GODOT%
  pause
  exit /b 1
)
if not exist "%~dp0jogo3d\modelos_pagos" mkdir "%~dp0jogo3d\modelos_pagos"
if exist "%USERPROFILE%\Downloads\Paradise3D\heroi_tripo_knight.glb" if not exist "%~dp0jogo3d\modelos_pagos\heroi_tripo_knight.glb" copy "%USERPROFILE%\Downloads\Paradise3D\heroi_tripo_knight.glb" "%~dp0jogo3d\modelos_pagos\" >nul
if exist "%USERPROFILE%\Downloads\Paradise3D\heroi_cor_corrigida.jpg" copy /y "%USERPROFILE%\Downloads\Paradise3D\heroi_cor_corrigida.jpg" "%~dp0jogo3d\modelos_pagos\" >nul
if exist "%USERPROFILE%\Downloads\Paradise3D\animacoes" xcopy /y /q /i "%USERPROFILE%\Downloads\Paradise3D\animacoes\*.fbx" "%~dp0jogo3d\modelos_pagos\animacoes\" >nul
"%GODOT%" --headless --path "%~dp0." --import >nul 2>&1
"%GODOT%" --path "%~dp0." res://jogo3d/teste_vila.tscn
