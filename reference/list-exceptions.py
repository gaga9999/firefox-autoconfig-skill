#!/usr/bin/env python3
"""Zeigt die Ausnahmen der Liste "Cookies und Website-Daten beim Beenden loeschen".

Liest (nur lesend, ueber eine Kopie) permissions.sqlite aus dem Firefox-Profil.

  python -I list-exceptions.py            # aktives Profil
  python -I list-exceptions.py --profile "<Pfad zum Profil>"
"""
import argparse
import configparser
import os
import shutil
import sqlite3
import sys
import tempfile

TYPE = "persist-data-on-shutdown"


def active_profile():
    appdata = os.environ.get("APPDATA", "")
    base = os.path.join(appdata, "Mozilla", "Firefox")
    ini_path = os.path.join(base, "profiles.ini")
    cfg = configparser.ConfigParser()
    cfg.read(ini_path, encoding="utf-8")
    for section in cfg.sections():
        if section.startswith("Install") and cfg.has_option(section, "Default"):
            return os.path.join(base, cfg.get(section, "Default").replace("/", os.sep))
    if cfg.has_option("Profile0", "Path"):
        path = cfg.get("Profile0", "Path")
        return path if os.path.isabs(path) else os.path.join(base, path.replace("/", os.sep))
    raise SystemExit("Kein Firefox-Profil gefunden - bitte --profile angeben.")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--profile")
    args = ap.parse_args()

    profile = args.profile or active_profile()
    db = os.path.join(profile, "permissions.sqlite")
    if not os.path.exists(db):
        raise SystemExit(f"permissions.sqlite nicht gefunden: {db}")

    tmpdir = tempfile.mkdtemp(prefix="ffperm-")
    try:
        snapshot = os.path.join(tmpdir, "permissions.sqlite")
        shutil.copyfile(db, snapshot)
        con = sqlite3.connect(snapshot)
        rows = con.execute(
            "select origin, permission, expireType, modificationTime "
            "from moz_perms where type = ? order by origin",
            (TYPE,),
        ).fetchall()
        con.close()
    finally:
        shutil.rmtree(tmpdir, ignore_errors=True)

    print(f"Profil: {profile}")
    print(f"Ausnahmen ({TYPE}): {len(rows)}")
    for origin, permission, expire_type, mtime in rows:
        state = "erlaubt" if permission == 1 else f"permission={permission}"
        print(f"  {origin:45s} {state}")


if __name__ == "__main__":
    sys.exit(main())
