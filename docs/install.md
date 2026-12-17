# Install and run

## Play v1.0.0

Open [GitHub Releases](https://github.com/Cees-Kettenis/the-cinder-league/releases) and expand **Assets** for the version you want. Download the archive for your system and extract it before starting the game.

| Platform | Archive | What to open |
| --- | --- | --- |
| Linux x86-64 | `The-Cinder-League-1.0.0-linux-x86_64.tar.gz` | Run `./The-Cinder-League.x86_64` from the extracted folder. |
| Windows x86-64 | `The-Cinder-League-1.0.0-windows-x86_64.zip` | Open `The Cinder League.exe` with `The Cinder League.pck` beside it. |
| macOS, Intel and Apple Silicon | `The-Cinder-League-1.0.0-macos-universal.zip` | Open `The Cinder League.app`. The app has an ad-hoc signature and no notarization, so macOS may block it. |

The release bundles include the game runtime. The release page also provides `SHA256SUMS.txt` for checking the downloads.

For a LAN duel, install the same release on both computers. If you can’t find a lobby, check the [LAN firewall settings](how-to-play.md#if-the-lobby-is-missing).

The desktop build checks include launching the exported Linux game. A hands-on macOS playtest is still pending.

## Run from source

1. Install the **Standard** [Godot 4.7.2 editor](https://godotengine.org/download/archive/4.7.2-stable/).
2. Download **Source code (zip)** from [GitHub Releases](https://github.com/Cees-Kettenis/the-cinder-league/releases) and extract it, or clone the [game repository](https://github.com/Cees-Kettenis/the-cinder-league) for the latest changes.
3. In Godot’s Project Manager, choose **Import** and select [project.godot](../project.godot). Wait for the asset import, then press **F5** to play.

If `godot` is on your PATH, you can import and launch from the repository root.

```bash
godot --headless --path . --import
godot --path .
```

For editor work and source play, the Standard editor is enough. Install matching export templates when [building standalone packages](contributing/desktop-builds.md).

Next up is [your first bout](how-to-play.md). If you’re editing the game, see [Contributing](../CONTRIBUTING.md).
