# pipes-mac-saver

A Mac screensaver: glossy 3D pipes grow through black space, turn at random, then drain away.
An original take on the 1990s pipes genre. Needs macOS 12 or later.

![Colorful glossy 3D pipes filling a black screen](screenshots/full.png)

| A new scene | With smooth bends only |
| --- | --- |
| ![A few pipes starting to grow](screenshots/start.png) | ![Pipes with rounded corners](screenshots/bends.png) |

Screenshots are from the browser mockup. The Mac version may differ slightly in gloss and brightness.

## Install

1. Copy this folder to your Mac.
2. In Terminal, type `bash ` (with a space), drag `install.command` onto the window and press Return.
3. If asked, install Apple's Command Line Tools, then repeat step 2.
4. Open System Settings > Screen Saver and choose pipes-mac-saver. If it isn't listed, quit and reopen System Settings.

Options has speed, pipes at once, thickness, shininess and joints.

## Reinstall or update

Run `reinstall.command` the same way. It gets the latest version (if you cloned this repo with git),
rebuilds it and closes System Settings so the new version loads. Your options are kept.

## Uninstall

In Terminal, type `bash ` (with a space), drag `uninstall.command` onto the window and press Return.
This removes the screensaver and its saved options. You can then delete this folder.

## Mockup

`mockup/index.html` is the browser version used to pick the look. Open it in any browser (needs internet for three.js).
