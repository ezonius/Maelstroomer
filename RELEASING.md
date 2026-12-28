# Releasing Maelstroomer

The repository includes two GitHub Actions workflows:

- `.github/workflows/github-release.yml` creates a GitHub Release and attaches
  `Maelstroomer-<version>.zip` when a `v*` tag is pushed (or when dispatched manually).
- `.github/workflows/upload-to-nexusmods.yml` packages the mod and uploads it to Nexus Mods through
  the Nexus Mods v3 API, updates the mod version to match the uploaded file, and updates the mod
  page summary and full description from `info.json` and `NEXUS_DESCRIPTION.bbcode`.

It runs on `v*` tag pushes, on published GitHub Releases, and on manual dispatch. If a release is
published manually, it also attaches the packaged zip to that release.

There is also `.github/workflows/update-nexus-description.yml`, a manual-only workflow that updates
only the Nexus mod summary and full description from `info.json` and `NEXUS_DESCRIPTION.bbcode`,
without uploading a file or creating a release.

## One-time Nexus Mods setup

1. Create the mod page on Nexus Mods and upload the first file (or let the workflow create a file).
2. Create a repository **Actions secret** named `NEXUSMODS_API_KEY` with your personal Nexus Mods
   API key.
3. The workflow needs the Nexus Mods **mod page ID** (the number in the mod page URL,
   `https://www.nexusmods.com/warhammer40kdarktide/mods/<ID>`). Either:
   - add it as a repository **Actions variable** named `NEXUSMODS_MOD_ID`, or
   - add it as an Actions secret named `NEXUSMODS_MOD_ID`.

   For backwards compatibility with the original setup, the workflow also accepts the mod page ID
   in an Actions secret named `NEXUSMODS_FILE_ID`. Despite the old name, if that value is the page
   URL number the workflow treats it as the mod page ID and finds the file to update itself.

4. Optionally set a repository **Actions variable** `NEXUSMODS_FILE_ID` to the ID of a specific
   Nexus Mods file entry (Files tab -> Advanced). If it is omitted, the workflow uses the mod's
   active file (or creates a new file if the page has none).

The Nexus workflow does not have a publish step, so it leaves an unpublished Nexus Mods page
unpublished. Pushing a `v*` tag does create a public GitHub Release.

## Packaging locally

Run `pwsh ./package.ps1` from the mod repository (PowerShell 7 works on Windows, Linux, and macOS).
It reads the version from `info.json` and creates `dist/Maelstroomer-<version>.zip` with the
`Maelstroomer/` folder layout expected by mod managers.

## Releasing a version

1. Update `"version"` in `info.json` (for example, `1.0.0` -> `1.0.1`).
2. Commit the change.
3. Create and publish a GitHub Release with a matching tag (for example, `v1.0.1`).

Publishing the release runs the workflow automatically. It builds the archive, saves it as a
workflow artifact, uploads a new Nexus Mods file version, updates the Nexus mod version, and
updates the Nexus page summary and description. If the release body contains text, it is added as
the changelog for that version.

You can also run the workflows manually from the Actions tab:

- **Create GitHub Release**: set `tag` (for example `v1.0.1`) and leave `dry_run` enabled to only
  package the zip artifact, or disable it to create/update the GitHub Release and attach the zip.
- **Upload to Nexus Mods**: leave `dry_run` enabled to only build and inspect the zip artifact.
- Leave `version` empty to use the version from `info.json`; if you set it, the packaged
  `info.json` is updated in the workspace to match so the archive and Nexus version agree.
- Leave `mod_id` empty to use `NEXUSMODS_MOD_ID` (or the legacy `NEXUSMODS_FILE_ID` secret fallback).
- Leave `file_id` empty to use the `NEXUSMODS_FILE_ID` repository variable, or let the workflow
  resolve the mod's active file automatically.
- Set `changelog` to add a Nexus Mods changelog entry for the version.
