#!/usr/bin/env python3
"""Upload the built zip to Modrinth, tagged for every release from MC_FROM to MC_TO."""
import json, os, sys, urllib.request

API = "https://api.modrinth.com/v2"
UA = "hackfireoffical/Celestia (github actions)"
FROM, TO = os.environ.get("MC_FROM", "1.7"), os.environ.get("MC_TO", "26.4.1")
SLUG = os.environ.get("MODRINTH_SLUG", "celestiasky")

def get(path):
    req = urllib.request.Request(API + path, headers={"User-Agent": UA})
    return json.load(urllib.request.urlopen(req))

def key(version):
    """1.7 -> (1, 7, 0), 26.4.1 -> (26, 4, 1)."""
    parts = [int(p) for p in version.split(".")]
    return tuple(parts + [0] * (3 - len(parts)))

def game_versions():
    releases = [t["version"] for t in get("/tag/game_version") if t["version_type"] == "release"]
    picked = sorted((v for v in releases if key(FROM) <= key(v) <= key(TO)), key=key)
    if not picked:
        sys.exit(f"no Minecraft releases between {FROM} and {TO}")
    print(f"{len(picked)} versions: {picked[0]} .. {picked[-1]}")
    return picked

def main():
    if "--dry-run" in sys.argv:
        game_versions()
        return
    token = os.environ["MODRINTH_TOKEN"]
    zip_path, version = sys.argv[1], sys.argv[2]
    project_id = get(f"/project/{SLUG}")["id"]
    data = {
        "name": f"Celestia {version}",
        "version_number": version,
        "changelog": os.environ.get("CHANGELOG", "See GitHub release notes."),
        "dependencies": [],
        "game_versions": game_versions(),
        "version_type": os.environ.get("VERSION_TYPE", "release"),
        "loaders": ["iris", "optifine"],
        "featured": True,
        "project_id": project_id,
        "file_parts": ["file"],
        "primary_file": "file",
    }
    boundary = "----celestia"
    body = b""
    body += f'--{boundary}\r\nContent-Disposition: form-data; name="data"\r\nContent-Type: application/json\r\n\r\n'.encode()
    body += json.dumps(data).encode() + b"\r\n"
    body += (f'--{boundary}\r\nContent-Disposition: form-data; name="file"; filename="{os.path.basename(zip_path)}"\r\n'
             "Content-Type: application/zip\r\n\r\n").encode()
    body += open(zip_path, "rb").read() + f"\r\n--{boundary}--\r\n".encode()
    req = urllib.request.Request(API + "/version", data=body, method="POST", headers={
        "Authorization": token, "User-Agent": UA,
        "Content-Type": f"multipart/form-data; boundary={boundary}"})
    print(urllib.request.urlopen(req).read().decode()[:300])

main()
