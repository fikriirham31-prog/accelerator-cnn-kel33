@echo off
REM ==========================================================================
REM Compile + program varian DEMO DE1 lewat command line (tanpa GUI Quartus).
REM Pakai:  buka Command Prompt, cd ke folder quartus_de1_demo, lalu
REM           compile_dan_program.bat            compile lalu program
REM           compile_dan_program.bat compile    compile saja
REM           compile_dan_program.bat program    program saja (.sof sudah ada)
REM Ubah QBIN kalau Quartus II 13.0sp1 diinstal di folder lain.
REM ==========================================================================
set QBIN=C:\altera\13.0sp1\quartus\bin64
if not exist "%QBIN%\quartus_sh.exe" set QBIN=C:\altera\13.0sp1\quartus\bin
set PROJ=cnn_accel_de1_demo

if /I "%1"=="program" goto program

echo === Compile %PROJ% (Analysis, Fitter, Assembler, TimeQuest) ...
"%QBIN%\quartus_sh.exe" --flow compile %PROJ%
if errorlevel 1 (
  echo.
  echo COMPILE GAGAL. Lihat pesan error di atas atau output_files\%PROJ%.map.rpt
  exit /b 1
)
echo.
echo === Ringkasan resource (output_files\%PROJ%.fit.summary)
type output_files\%PROJ%.fit.summary
echo.
echo === Ringkasan timing (output_files\%PROJ%.sta.summary), slack harus positif
type output_files\%PROJ%.sta.summary
if /I "%1"=="compile" exit /b 0

:program
echo.
echo === Kabel yang terdeteksi:
"%QBIN%\quartus_pgm.exe" -l
echo === Program %PROJ%.sof lewat USB-Blaster (JTAG). Switch RUN/PROG harus di RUN.
"%QBIN%\quartus_pgm.exe" -c USB-Blaster -m JTAG -o "p;output_files\%PROJ%.sof"
if errorlevel 1 (
  echo PROGRAM GAGAL. Cek kabel USB-Blaster, driver, board nyala, switch RUN.
  exit /b 1
)
echo SELESAI. Tunggu sebentar, LEDR1 dan LEDG1 harus nyala, HEX = 0 dan hasil indeks 0.
