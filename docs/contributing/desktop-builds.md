# Desktop builds

See [Install and run](../install.md) to play a published build.

## Build on GitHub

Select **Actions → Desktop release → Run workflow** and choose the branch to build. The job imports assets, checks content, runs campaign and two-client LAN tests, and exports Linux x86-64, Windows x86-64, and macOS Universal. Download the three packages and their SHA-256 checksums from the `cinder-league-desktop` artifact.

The [release workflow](../../.github/workflows/release.yml) pins Godot and its export templates. Manual runs build test packages with a `-dev` suffix and never publish a release.

## Publish a release

1. Set the numeric `config/version` in [project.godot](../../project.godot). Use two or three numbers, such as `2.0` or `1.0.0`.
2. Add the release at the top of the [changelog](../../CHANGELOG.md). Use a heading like `## 1.0.0 - 2026-12-16` for a stable release or `## 2.0-beta - 2026-12-16` for a beta. Use the actual release date and write the player-facing notes beneath it. Use `###` for subsections. The next `##` heading ends the notes.
3. Update the download links in the [README](../../README.md) and [install guide](../install.md). Commit and push the release changes.
4. Tag that commit with `v` followed by the exact changelog version. For example, a stable release of version `1.0.0` uses the following commands.

```bash
git tag -a v1.0.0 -m "The Cinder League 1.0.0"
git push origin refs/tags/v1.0.0
```

A tag push builds the packages and publishes them with the matching changelog entry. A mismatched tag, missing entry, duplicate entry or empty notes stop the build. Both stable and beta tags publish as **Latest**, as with Beta 2. You can skip creating a draft. If a draft exists, the workflow keeps its title and replaces its notes with the changelog text. Rerunning the job leaves a published release alone.

Check **Actions → Desktop release** and the public release page. Download all three archives and `SHA256SUMS.txt` into one directory and run `sha256sum -c SHA256SUMS.txt` there.

## Build locally on Linux

Install the Standard Godot editor and its matching export templates. Ensure Bash, `curl`, `zip`, `tar`, and `sha256sum` are available. Run the [build script](../../tools/build-release.sh) from the repository root.

```bash
bash tools/build-release.sh
```

The script writes development archives and checksums to the ignored `dist/` folder. Pass a directory argument to build elsewhere. Set `GODOT_BIN` if the editor is installed under a different name.

To rehearse a release locally, set `RELEASE_TAG` to match the project version and changelog. This checks the tag and writes the release packages and extracted `release-notes.md` to the chosen directory without creating a tag or contacting GitHub Releases.

```bash
RELEASE_TAG=v2.0-beta bash tools/build-release.sh dist/rehearsal
```

## Exported content

The [export presets](../../export_presets.cfg) exclude documentation, tests, tools, and local build output. Put guide screenshots under `docs/assets/`, where `.gdignore` also keeps them out of Godot’s imports. The build script copies the game license, credits, and third-party notices into each archive alongside the game.
