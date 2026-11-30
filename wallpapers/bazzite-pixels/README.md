# Bazzite Pixels

A 96-second lock-screen animation for KDE Plasma 6. The Bazzite wordmark forms a constellation and fires a synchronized barrage across Earth. The etched planet fractures, and a black hole swallows the reformed letters. Meteor showers and galaxy bursts follow the nebula. The wordmark then becomes a retro-futuristic starship, jumps to warp, and settles beside a ringed planet and distant galaxies.

Install for your user from the repository root.

```sh
kpackagetool6 --type Plasma/Wallpaper --install ./wallpapers/bazzite-pixels
```

For an existing installation, use `--upgrade` in place of `--install`. In System Settings, search for **Screen Locking**, open **Appearance**, and select **Bazzite Pixels** as the lock-screen wallpaper.

The Earth, black hole, nebula, starship, and destination artwork were generated with OpenAI ImageGen. Qt Quick Canvas renders the camera motion, beams, debris, galaxy bursts, warp effect, and lettering. After five minutes of animation, the wallpaper holds the destination view.
