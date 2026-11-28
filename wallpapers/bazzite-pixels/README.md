# Bazzite Pixels

A 49-second lock-screen animation for KDE Plasma 6. Beams carve the Bazzite wordmark into Earth, the planet splits, and a black hole swallows the reformed lettering. The loop ends with the title at the center of an expanding nebula.

Install for your user from the repository root.

```sh
kpackagetool6 --type Plasma/Wallpaper --install ./wallpapers/bazzite-pixels
```

For an existing installation, use `--upgrade` in place of `--install`. In System Settings, search for **Screen Locking**, open **Appearance**, and select **Bazzite Pixels** as the lock-screen wallpaper.

The Earth, black hole, and nebula plates were generated with OpenAI ImageGen. The camera movement, beams, debris, and lettering are rendered in Qt Quick Canvas. The animation runs for up to five minutes before holding the final nebula.
