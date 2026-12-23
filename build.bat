@echo off
echo Compilation des ressources...
brcc32 mp3play.rc
if errorlevel 1 goto err

echo Assemblage de mp3play.asm...
tasm32 /ml /m3 mp3play.asm
if errorlevel 1 goto err

echo Edition de liens...
tlink32 /Tpe /aa /c mp3play.obj, mp3play.exe,, import32.lib,, mp3play.res
if errorlevel 1 goto err

del *.map *.obj *.res 2>nul
echo Compilation reussie : mp3play.exe
goto end

:err
echo Erreur lors de la compilation.
pause

:end
