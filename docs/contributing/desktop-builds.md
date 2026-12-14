# Desktop builds

See [Install and run](../install.md) to play a published build.

## Build on GitHub

Select **Actions → Desktop release → Run workflow** and choose the branch to build. The job imports assets, runs the content and playtest checks, and exports Linux x86-64, Windows x86-64, and macOS Universal. Download the three packages and their SHA-256 checksums from the `cinder-league-desktop` artifact.

The [release workflow](../../.github/workflows/release.yml) pins Godot and its export templates. A manually started build uploads an artifact for testing. Pushing a matching `v*-beta` tag also runs the publish job, which verifies the checksums and publishes the build as the latest GitHub release.

## Publish a beta as a regular release

1. Set the numeric `config/version` in [project.godot](../../project.godot). Update the download links in the [README](../../README.md) and [install guide](../install.md). Check the release commit and push it to GitHub. Use the same number in the tag, with a `v` prefix and a `-beta` suffix. Beta 1 uses version `1.0` and tag `v1.0-beta`.
2. Write the release notes and create a GitHub draft **before pushing the tag**. The workflow keeps the draft’s title and notes, clears the prerelease flag and marks the release as latest. If it finds no draft, it generates notes automatically.
3. Push the tag from the commit you used for the draft. Watch **Actions → Desktop release** until the build and publish jobs pass.
4. Open the public release and check that **Assets** contains all three packages and `SHA256SUMS.txt`. Download the files and run `sha256sum -c SHA256SUMS.txt` in that directory. Confirm that the release is marked **Latest** on GitHub.

With the GitHub CLI signed in, these commands illustrate steps 2 and 3 for a release commit at `HEAD` and notes in `release-notes.md`.

```bash
tag=v1.0-beta
release_commit=$(git rev-parse HEAD)
gh release create "$tag" --draft --prerelease=false --target "$release_commit" \
  --title "Beta 1" --notes-file release-notes.md &&
git tag -a "$tag" -m "Beta 1" "$release_commit" &&
git push origin "refs/tags/$tag"
```

## Build locally on Linux

Install the Standard Godot editor and its matching export templates. Ensure Bash, `curl`, `zip`, `tar`, and `sha256sum` are available. Run the [build script](../../tools/build-release.sh) from the repository root.

```bash
bash tools/build-release.sh
```

The archives and checksums are written to the ignored `dist/` folder. Pass a directory argument to build elsewhere. Set `GODOT_BIN` if the editor isn’t available as `godot`.

## Exported content

The [export presets](../../export_presets.cfg) exclude documentation, tests, tools, and local build output. Put guide screenshots under `docs/assets/`, where `.gdignore` also keeps them out of Godot’s imports. The build script copies the game license, credits, and third-party notices into each archive alongside the game.
