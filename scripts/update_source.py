#!/usr/bin/env python3
"""Adiciona uma nova versão ao source do SideStore (formato AltStore/SideStore)."""
import argparse
import datetime
import json
import pathlib

p = argparse.ArgumentParser()
p.add_argument("path")
p.add_argument("--version", required=True)
p.add_argument("--build", required=True)
p.add_argument("--url", required=True)
p.add_argument("--size", type=int, required=True)
p.add_argument("--repo", required=True, help="dono/repositorio")
args = p.parse_args()

path = pathlib.Path(args.path)
source = json.loads(path.read_text(encoding="utf-8"))
owner = args.repo.split("/")[0]
raw = f"https://raw.githubusercontent.com/{args.repo}/main"

source["website"] = f"https://github.com/{args.repo}"
app = source["apps"][0]
app["iconURL"] = f"{raw}/sidestore/icon.png"

entry = {
    "version": args.version,
    "buildVersion": args.build,
    "date": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
    "localizedDescription": f"Versão {args.version}",
    "downloadURL": args.url,
    "size": args.size,
    "minOSVersion": "16.0",
}
versions = [v for v in app.get("versions", []) if v.get("version") != args.version]
app["versions"] = [entry] + versions

path.write_text(json.dumps(source, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
print(f"apps.json atualizado para {args.version} ({args.build})")
