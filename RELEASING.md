# Releasing Maelstroomer

The repository includes a GitHub Actions workflow at
`.github/workflows/upload-to-nexusmods.yml`. It packages the mod as a `Maelstroomer/` folder inside
`Maelstroomer-<version>.zip` and uploads it to an existing Nexus Mods file entry using
`Nexus-Mods/upload-action`.

## One-time Nexus Mods setup

1. Create the mod page on Nexus Mods and upload the first file manually (or via the workflow after
   configuring the IDs).
2. Find the Nexus **file ID** for the file entry that should receive future versions (Files tab ->
   Advanced, or the Manage Files page).
3. Create a repository **Actions secret** named `NEXUSMODS_API_KEY` with your personal Nexus Mods
   API key.
4. Create a repository **Actions variable** named `NEXUSMODS_FILE_ID` containing the file ID.

## Packaging locally

Run `pwsh ./package.ps1` from the mod repository (PowerShell 7 works on Windows, Linux, and macOS).
It reads the version from `info.json` and creates `dist/Maelstroomer-<version>.zip` with the
`Maelstroomer/` folder layout expected by mod managers.

## Releasing a version

1. Update `"version"` in `info.json` (for example, `1.0.0` -> `1.0.1`).
2. Commit the change.
3. Create and publish a GitHub Release with a matching tag (for example, `v1.0.1`).

Publishing the release runs the workflow automatically. It builds the archive, saves it as a
workflow artifact, and uploads it to Nexus Mods.

You can also run the workflow manually from the Actions tab:

- Leave `dry_run` enabled to only build and inspect the zip artifact.
- Leave `version` empty to use the version from `info.json`.
- Leave `file_id` empty to use the `NEXUSMODS_FILE_ID` repository variable.
