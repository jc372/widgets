# Pixel Voyage

A 96-second lock-screen animation for KDE Plasma 6. A word forms a constellation and fires a synchronized barrage across Earth. The etched planet fractures, and a black hole swallows the reformed letters. Meteor showers and galaxy bursts follow the nebula. The word then becomes a retro-futuristic starship, jumps to warp, and settles beside a ringed planet and distant galaxies.

Set the word in the wallpaper's settings (**Word**, up to 24 letters, digits, spaces and `: - . / ' ! ?`). Leave it empty to show your OS name and the current time, refreshed at the start of each loop.

Install for your user from the repository root.

```sh
kpackagetool6 --type Plasma/Wallpaper --install ./wallpapers/pixel-voyage
```

For an existing installation, use `--upgrade` in place of `--install`. In System Settings, search for **Screen Locking**, open **Appearance**, and select **Pixel Voyage** as the lock-screen wallpaper.

The Earth, black hole, nebula, starship, and destination artwork were generated with OpenAI ImageGen. Qt Quick Canvas renders the camera motion, beams, debris, galaxy bursts, warp effect, and lettering. After five minutes of animation, the wallpaper holds the destination view.

Created by ebott9066; the word layout and settings were added later.
