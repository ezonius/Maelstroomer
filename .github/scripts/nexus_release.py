#!/usr/bin/env python3
"""Upload a packaged Maelstroomer release to Nexus Mods via the v3 API."""

from __future__ import annotations

import argparse
import base64
import hashlib
import json
import os
import pathlib
import time
import urllib.error
import urllib.parse
import urllib.request

API_BASE = "https://api.nexusmods.com/v3"
GAME_DOMAIN = "warhammer40kdarktide"
USER_AGENT = "Maelstroomer-release-workflow"


class NexusApi:
    def __init__(self, api_key: str) -> None:
        self.api_key = api_key

    def request(self, method: str, path: str, body: dict | None = None) -> tuple[int, object]:
        data = None
        headers = {
            "apikey": self.api_key,
            "User-Agent": USER_AGENT,
            "Accept": "application/json",
        }

        if body is not None:
            data = json.dumps(body).encode("utf-8")
            headers["Content-Type"] = "application/json"

        request = urllib.request.Request(API_BASE + path, data=data, method=method, headers=headers)

        try:
            with urllib.request.urlopen(request, timeout=60) as response:
                payload = response.read().decode("utf-8", errors="replace")
                parsed = json.loads(payload) if payload.strip() else None
                return response.status, parsed
        except urllib.error.HTTPError as error:
            payload = error.read().decode("utf-8", errors="replace")
            raise RuntimeError(f"{method} {path} failed with {error.code}: {payload}") from error


def upload_file(api: NexusApi, archive: pathlib.Path) -> str:
    file_bytes = archive.read_bytes()
    md5_hex = hashlib.md5(file_bytes).hexdigest()
    md5_b64 = base64.b64encode(hashlib.md5(file_bytes).digest()).decode("ascii")

    _, create_response = api.request(
        "POST",
        "/uploads",
        {
            "size_bytes": len(file_bytes),
            "filename": archive.name,
            "md5": md5_hex,
        },
    )
    upload_data = create_response["data"]
    upload_id = upload_data["id"]
    presigned_url = upload_data["presigned_url"]
    print(f"Created upload session {upload_id}")

    put_headers = {
        "Content-Disposition": f'attachment; filename="{archive.name}"',
        "Content-MD5": md5_b64,
        "Content-Type": "application/octet-stream",
        "User-Agent": USER_AGENT,
    }
    put_request = urllib.request.Request(
        presigned_url,
        data=file_bytes,
        method="PUT",
        headers=put_headers,
    )
    try:
        with urllib.request.urlopen(put_request, timeout=120) as response:
            if response.status not in (200, 201, 204):
                raise RuntimeError(f"Upload PUT failed with {response.status}")
    except urllib.error.HTTPError as error:
        payload = error.read().decode("utf-8", errors="replace")
        raise RuntimeError(f"Upload PUT failed with {error.code}: {payload}") from error

    api.request("POST", f"/uploads/{upload_id}/finalise")
    print("Finalised upload; waiting for it to become available")

    for attempt in range(60):
        _, upload_response = api.request("GET", f"/uploads/{upload_id}")
        state = upload_response["data"]["state"]
        if state == "available":
            return upload_id
        print(f"Upload state: {state} (attempt {attempt + 1})")
        time.sleep(min(2 * (1.5 ** attempt), 15))

    raise RuntimeError(f"Upload {upload_id} did not become available in time")


def resolve_mod(api: NexusApi, mod_ref: str) -> dict:
    try:
        _, response = api.request(
            "GET", f"/games/{GAME_DOMAIN}/mods/{urllib.parse.quote(mod_ref, safe='')}"
        )
        return response["data"]
    except RuntimeError:
        _, response = api.request("GET", f"/mods/{urllib.parse.quote(mod_ref, safe='')}")
        return response["data"]


def resolve_file_id(api: NexusApi, internal_mod_id: str, explicit_file_id: str | None, file_name: str) -> str | None:
    if explicit_file_id:
        return explicit_file_id

    _, response = api.request("GET", f"/mods/{urllib.parse.quote(internal_mod_id, safe='')}/files")
    mod_files = response["data"].get("mod_files") or []
    if not mod_files:
        return None

    for mod_file in mod_files:
        if mod_file.get("name") == file_name:
            return str(mod_file["id"])

    for mod_file in mod_files:
        if mod_file.get("is_active"):
            return str(mod_file["id"])

    return str(mod_files[0]["id"])


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--archive", default="")
    parser.add_argument("--version", default="")
    parser.add_argument("--mod-ref", required=True)
    parser.add_argument("--file-id", default="")
    parser.add_argument("--name", default="Maelstroomer")
    parser.add_argument("--summary-file", required=True)
    parser.add_argument("--description-file", required=True)
    parser.add_argument("--changelog", default="")
    parser.add_argument("--skip-description", action="store_true")
    parser.add_argument("--description-only", action="store_true")
    args = parser.parse_args()

    archive = pathlib.Path(args.archive) if args.archive else None
    if not args.description_only:
        if not args.version:
            raise SystemExit("--version is required unless --description-only is set")
        if archive is None or not archive.is_file():
            raise SystemExit(f"Archive not found: {args.archive}")

    info = json.loads(pathlib.Path("info.json").read_text(encoding="utf-8"))
    summary = str(info.get("description") or "").strip()
    description = pathlib.Path(args.description_file).read_text(encoding="utf-8").strip()
    if len(summary) > 350:
        raise SystemExit("info.json description exceeds Nexus Mods' 350-character summary limit")
    if not description:
        raise SystemExit("Nexus description file is empty")

    nexus_key = os.getenv("NEXUS_API_KEY", "")
    if not nexus_key:
        raise SystemExit("NEXUS_API_KEY is not set")
    api = NexusApi(nexus_key)
    mod = resolve_mod(api, args.mod_ref)
    internal_mod_id = str(mod["id"])
    game_scoped_id = str(mod.get("game_scoped_id") or args.mod_ref)

    print(
        f"Resolved mod: name={mod.get('name')!r} status={mod.get('status')!r} "
        f"version={mod.get('version')!r}"
    )

    if not args.description_only:
        file_id = resolve_file_id(api, internal_mod_id, args.file_id or None, args.name)
        upload_id = upload_file(api, archive)

        if file_id:
            print(f"Uploading {args.version} as a new version of file {file_id}")
            _, response = api.request(
                "POST",
                f"/mod-files/{urllib.parse.quote(file_id, safe='')}/versions",
                {
                    "upload_id": upload_id,
                    "name": args.name,
                    "description": f"{args.name} {args.version} for Warhammer 40,000: Darktide.",
                    "version": args.version,
                    "file_category": "main",
                    "primary_mod_manager_download": True,
                    "allow_mod_manager_download": True,
                    "show_requirements_pop_up": False,
                    "update_mod_version": True,
                    "archive_existing_file": True,
                },
            )
            print(f"Created file version: {response['data']['version']['id']}")
        else:
            print(f"Creating new mod file for {args.version}")
            _, response = api.request(
                "POST",
                "/mod-files",
                {
                    "upload_id": upload_id,
                    "mod_id": game_scoped_id,
                    "name": args.name,
                    "description": f"{args.name} {args.version} for Warhammer 40,000: Darktide.",
                    "version": args.version,
                    "file_category": "main",
                    "primary_mod_manager_download": True,
                    "allow_mod_manager_download": True,
                    "show_requirements_pop_up": False,
                    "update_mod_version": True,
                },
            )
            created_id = response["data"].get("id")
            print(f"Created mod file: {created_id}")

    if not args.skip_description:
        print("Updating mod summary and full description")
        api.request(
            "PATCH",
            f"/mods/{urllib.parse.quote(internal_mod_id, safe='')}",
            {
                "summary": summary,
                "description": description,
            },
        )

    if not args.description_only and args.changelog.strip():
        print("Adding changelog entry")
        api.request(
            "POST",
            f"/mods/{urllib.parse.quote(internal_mod_id, safe='')}/changelogs",
            {
                "version": args.version,
                "changelog": args.changelog.strip(),
            },
        )

    updated = resolve_mod(api, game_scoped_id)
    updated_description = updated.get("description") or ""
    print(
        f"Done: status={updated.get('status')!r} version={updated.get('version')!r} "
        f"description_len={len(updated_description)} "
        f"github_link={'github.com/ezonius/Maelstroomer' in updated_description}"
    )


if __name__ == "__main__":
    main()
