# Contributing

`main` is protected: nobody (including the owner) pushes to it directly. Every change goes through an issue and a pull request.

## Workflow

1. **Open an issue** describing the bug or feature (use the templates).
2. **Create a branch** from an up-to-date `main`, named after the issue:
   ```sh
   git switch main && git pull
   git switch -c <type>/<issue#>-<short-name>   # e.g. fix/12-panel-position, feat/15-timer
   ```
   Types: `feat`, `fix`, `chore`, `docs`, `refactor`.
3. **Commit** in small, focused commits. Write messages in the imperative: `Fix panel closing on second click`.
4. **Build and test** locally:
   ```sh
   ./scripts/build.sh --install
   ```
5. **Open a pull request** and fill in the template. Put `Closes #<issue>` in the description so the issue closes on merge.
6. **Merge** once review comments are resolved. The branch is deleted automatically.

## Releases

1. Bump `CFBundleShortVersionString` and `CFBundleVersion` in `Resources/Info.plist` through a PR.
2. After merging, tag and release from `main`:
   ```sh
   git switch main && git pull
   ./scripts/build.sh
   ditto -c -k --sequesterRsrc --keepParent build/WakeWake.app build/WakeWake-vX.Y.Z.zip
   git tag -a vX.Y.Z -m "WakeWake vX.Y.Z" && git push origin vX.Y.Z
   gh release create vX.Y.Z build/WakeWake-vX.Y.Z.zip --title "WakeWake vX.Y.Z" --generate-notes
   ```

Versioning follows [SemVer](https://semver.org): `MAJOR.MINOR.PATCH`.
