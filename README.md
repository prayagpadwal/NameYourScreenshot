<p align="center"><img src="Assets/AppIcon.png" width="128" alt="NameYourScreenshot icon"></p>
<h1 align="center">NameYourScreenshot</h1>
<p align="center">Gives every screenshot a real name, on your Mac. A free, open source menu-bar app.</p>

https://github.com/user-attachments/assets/fe4ae4fc-903f-4734-94ce-5db1d7d34e40

<p align="center"><sub>🔊 GitHub starts videos muted. Click the speaker to hear it.</sub></p>

Take a screenshot as usual. Moments later, `Screenshot 2026-12-26 at 9.41.07 AM.png` is called
`Juniper Bakery Order.png`, and a small note under the menu-bar icon offers to undo it.

<p align="center"><img src="docs/media/rename-popup.jpg" width="760" alt="A screenshot of a bakery receipt is renamed Juniper Bakery Order, with an Undo button"></p>

| To | Do this |
|---|---|
| **Name new screenshots** | Nothing. Take them with ⇧⌘3, ⇧⌘4 or ⇧⌘5 and they're named as they land. |
| **Name older screenshots** | Click the menu-bar icon › **Tidy Up**. One **Undo Last Batch** puts them all back. |
| **Name any images** | Drag images or folders onto the menu-bar icon, or right-click them in Finder › **Open With** › NameYourScreenshot. They're renamed where they are. |
| **Undo a name** | Click **Undo** on the note, or in the menu's Recent list. |
| **Try a new name** | Click ↻ next to a file in the Recent list. |

- **Private.** Apple's Vision reads the text and Apple's on-device model writes the name. The app makes no network connections.
- **Reads the content, not the chrome.** For full-screen shots it looks at the window you were using and ignores the menu bar, tabs and sidebars.
- **Safe.** Only the name changes. The file's contents and dates stay the same, and every rename can be undone.

## Requirements

- A Mac with **Apple silicon (M1 or newer)** and **macOS 26 or later**
- **Apple Intelligence** turned on for the best names. Without it, the app uses the most prominent line of text in the screenshot.

## Install

There is no ready-made download yet, so you build it on your Mac. It takes a few minutes.

**1. Install [Xcode](https://apps.apple.com/app/xcode/id497799835)** (26 or newer) from the App Store and open it once.

**2. Download and build NameYourScreenshot.** In Terminal:

```bash
git clone https://github.com/prayagpadwal/NameYourScreenshot.git
cd NameYourScreenshot
scripts/build-app.sh
```

**3. Copy it to your Applications folder and open it:**

```bash
mkdir -p ~/Applications && ditto build/NameYourScreenshot.app ~/Applications/NameYourScreenshot.app
```

```bash
open ~/Applications/NameYourScreenshot.app
```

### First use

Look for the icon in the menu bar. The app watches the folder macOS saves screenshots to, which is usually
the Desktop. The first time it renames something there, macOS asks for permission to access that folder.

Only screenshots taken while the app is running are named automatically. Use **Tidy Up** for the ones already
there. Click the icon to pause it or to watch a different folder. It doesn't open at login on its own; to do that,
add it in System Settings › General › Login Items.

### Update

```bash
git pull && scripts/build-app.sh && ditto build/NameYourScreenshot.app ~/Applications/NameYourScreenshot.app
```

Each build counts as a new app to macOS, so it may ask for folder access again.

### Uninstall

Quit NameYourScreenshot from its menu and move `~/Applications/NameYourScreenshot.app` to the Trash. To remove
its rename history and settings too:

```bash
rm -rf ~/Library/Application\ Support/NameYourScreenshot && defaults delete app.nameyourscreenshot
```

Renamed files keep their new names. Each one also keeps its original name in a small hidden attribute
(`app.nameyourscreenshot.original-name`), which does nothing once the app is gone.

## Contributing

Bug reports and pull requests are welcome.

- Run the tests with `swift test`.
- See why a screenshot got its name with `swift run nys-explain <image>`. It prints the text the app read and the
  name it chose.
- `Sources/NameYourScreenshotCore` holds everything testable: reading, naming, renaming and undo.
  `Sources/NameYourScreenshot` is the menu-bar app.

Please submit only code and artwork that you have the right to share under the MIT licence.

## Licence and trademarks

The code is under the [MIT licence](LICENSE). The **NameYourScreenshot name and icon are not covered by it**: if
you publish a modified version, please give it a different name and icon.

## Background

NameYourScreenshot was written from scratch after looking at the public website of
[Nameshot](https://nameshot.app), a paid Mac app built on a similar idea. No code, artwork, text or files from
Nameshot were used, and its app was never downloaded or taken apart. The icon, demo video, music and sample
screenshots were all made for this project, and every name and business in them is made up.

NameYourScreenshot is an independent project. It is not affiliated with or endorsed by Nameshot, its maker
Shapes & Stories LLC, Apple or any other company. Mac, macOS and Apple Intelligence are trademarks of Apple Inc.
