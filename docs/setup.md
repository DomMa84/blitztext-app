# Setup

## 1. Install

Either download the signed app from the [releases page](https://github.com/cmagnussen/blitztext-app/releases/latest), or build it:

```bash
brew install xcodegen
xcodebuild -downloadComponent MetalToolchain   # once; the local language model (MLX) needs it
git clone https://github.com/cmagnussen/blitztext-app.git
cd blitztext-app
./build.sh --install --run
```

The app is installed to `/Applications/DoMa Talk.app` and appears in the menu bar.

### Installer without Xcode

The workflow **Installer** (`.github/workflows/dmg.yml`) builds the installer `DoMa-Talk-<version>.pkg` and the disk image `DoMa-Talk-<version>.dmg` on GitHub's Macs, so a Mac with little free space does not need Xcode:

Nothing builds by itself: pull requests and merges start no GitHub Mac, only a new version does. The checks (build and unit tests, `.github/workflows/ci.yml`) run only from **Actions > CI > Run workflow**, for example on `main` before a release.

- **Actions > Installer > Run workflow** (pick the branch): open the run and download **DoMa-Talk-Installer** under Artifacts (a ZIP that holds the installer and the DMG; you must be signed in to GitHub). Good for trying a branch.
- **A published release** (the permanent download page): both are attached to it as `DoMa-Talk-<tag>.pkg` and `DoMa-Talk-<tag>.dmg`, with the install steps below the notes. Make one under **Releases > Draft a new release**: a new tag on `main` named after the original's version and a running number, e.g. `v1.18.1-1`, `v1.18.1-2`; then **Publish release**. Artifacts expire after 90 days, releases stay.
- **Only the two newest releases stay:** the new one and the one before it, as the way back. Publishing `v1.18.1-3` removes `v1.18.1-1` with its tag, once `v1.18.1-2` has run without trouble long enough for you to move on.

To build them on your own Mac instead: `./build.sh --pkg --dmg` writes both to `dist/` (`python3 -m pip install dmgbuild` gives the DMG its window layout).

**Installer (recommended, also for updates):** open the `.pkg` and click through. If DoMa Talk is still running, the installer offers to close it first ("Programme schließen und fortfahren"), then puts the app into `/Applications` and starts it again. Settings, the Keychain and the models stay where they are, also on an external SSD.

**DMG:** open it and drag **DoMa Talk** onto **Programme**. Quit a running DoMa Talk first (menu bar icon > Beenden), otherwise Finder cannot replace it. Any other folder works too, for example on an external SSD; that drive must then be connected whenever DoMa Talk starts.

These builds are signed ad hoc, not notarized by Apple. The first time you open one, macOS says it could not check the installer or the app. Click **Fertig**, open **System Settings > Privacy & Security**, click **Open Anyway** next to it and confirm. An app installed with the installer then opens without asking again. Every new build also needs **Accessibility** again: in DoMa Talk under Allgemein, click "Freigabe zurücksetzen".

## 2. Permissions

- **Microphone:** to record.
- **Accessibility:** to paste into the app you are using. Without it, results stay on the clipboard.

If paste stops working after an update or rebuild, open **System Settings > Privacy & Security > Accessibility**, remove old Blitztext entries, add the current app and restart Blitztext.

## 3. Local Speech Model

Open **Settings > Modelle > Spracherkennung**, pick a model and load it once:

- **Parakeet Ultra** (recommended on Apple silicon): fast, 25 European languages, about 630 MB.
- **Whisper Large v3 Turbo / Small:** about 100 languages, slower.

After a macOS update the first dictation can take a few minutes while macOS prepares the model for the Neural Engine. Blitztext shows a hint; keep it running.

## 4. Writing Modes

Blitztext+, $%&! and :) need a language model:

- **Apple Intelligence** (macOS 26, turned on in System Settings): runs on your Mac. Nothing to configure.
- **Your own model provider** (optional): **Settings > Modelle > Modell-Anbieter**, choose a provider, paste your API key, test the connection. Local servers such as Ollama or LM Studio work via "Eigene Adresse".

## 5. Shortcuts

`fn` shortcuts only work on Apple keyboards. For other keyboards set your own shortcut per mode in **Settings > Allgemein > Tastenkürzel** (e.g. `⌃⌥D` or `F13`). An own shortcut replaces the `fn` shortcut of that mode. `fn` itself cannot be part of an own shortcut.

**Halten:** hold to record, release to process. **Drücken:** press to start, press again or `Esc` to stop.

## 6. Changes From The Original (Fork)

This fork does not take over the original's changes by itself. Every Monday `.github/workflows/upstream-check.yml` compares it with [cmagnussen/blitztext-app](https://github.com/cmagnussen/blitztext-app); when something is new there, it opens an issue **Neu im Original** (label `upstream`) with one checkbox per change, its description and the new versions. Tick what you want and take those changes over one by one as pull requests. **Actions > Upstream check > Run workflow** checks right away; `python3 scripts/upstream-check.py --dry-run` prints the list locally.

The next issue lists only what came after the last one, and changes already taken over (cherry-picked) are left out. Issues must be on for the fork: **Settings > General > Features > Issues**.
