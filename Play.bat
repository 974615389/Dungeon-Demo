@echo off
setlocal
pushd "%~dp0"
if not exist "Godot.exe" goto missing
if not exist "Dungeon\project.godot" goto missing
if /i "%~1"=="preview" (
  if not exist Preview mkdir Preview
  start "" /wait "%CD%\Godot.exe" --path "%CD%\Dungeon" -- --shot
) else (
  start "" "%CD%\Godot.exe" --path "%CD%\Dungeon"
)
popd
exit /b
:missing
echo Extract the entire Windows demo ZIP before playing.
echo Source checkout: put the Godot 4.7.2 Windows executable beside Play.bat as Godot.exe.
pause
popd
exit /b 1
