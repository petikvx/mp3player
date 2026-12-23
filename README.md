# Lecteur MP3 en TASM 5.0 (Win32 / MCI)

Un lecteur MP3 léger avec interface graphique Win32 écrit en assembleur **TASM 5.0**, utilisant l'API multimédia Windows (`winmm.dll` / `mciSendStringA`).

![Capture d'écran](screenshot.bmp)

## Fonctionnalités
- **Contrôles de lecture** : Ouvrir, Lecture, Pause, Stop (remise au début), Précédent, Suivant.
- **Barre de défilement & Temps** : progression en temps réel (`MM:SS / MM:SS`) et déplacement dans le morceau.
- **Contrôle du volume** : barre de volume (`0` à `1000`).
- **Liste de lecture (Playlist)** : ajout de morceaux, double-clic pour lire, enchaînement automatique à la fin du morceau.
- **Glisser-déposer (Drag & Drop)** : déposez un ou plusieurs fichiers `.mp3` directement sur la fenêtre.
- **Tags ID3v1** : affichage automatique `Titre - Artiste` s'ils sont présents.
- **Raccourcis clavier** : `Espace` (Lecture/Pause), flèches `Gauche` / `Droite` (-5s / +5s).
- **Icône rétro MP3** intégrée via ressource `.rc`.

## Fichiers
- `mp3play.asm` : Code source assembleur Win32.
- `mp3play.rc` / `mp3play.ico` : Ressource et icône rétro 32×32.
- `build.bat` : Script de compilation pour Windows XP avec TASM5 (nettoie `.map`, `.obj`, `.res`).

## Compilation (sous Windows XP / TASM5)
Assurez-vous que `brcc32.exe`, `tasm32.exe`, `tlink32.exe` et `import32.lib` sont accessibles, puis lancez :

```bat
build.bat
```

Ou manuellement :
```bat
brcc32 mp3play.rc
tasm32 /ml /m3 mp3play.asm
tlink32 /Tpe /aa /c mp3play.obj, mp3play.exe,, import32.lib,, mp3play.res
```
