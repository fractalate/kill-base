"""Scan from the project root. Only acknowledge a scan after recording follow-up work."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import tempfile

STATE = Path("implementation/design_state.json")


def scan(directory, prefix=""):
    hashes = {}
    for path in sorted(directory.iterdir()):
        key = prefix + path.name
        if path.is_symlink():
            continue
        if path.is_dir():
            hashes.update(scan(path, key + "/"))
        elif path.suffix.lower() == ".md":
            hashes[key] = hashlib.sha256(path.read_bytes()).hexdigest()
    return hashes


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--review", metavar="SCAN_ID", help="acknowledge this exact scan")
    args = parser.parse_args()
    current = scan(Path("design"))
    token = hashlib.sha256(json.dumps(current, sort_keys=True).encode()).hexdigest()
    if args.review and args.review != token:
        parser.error("Design changed since review. Scan again.")
    try:
        state = json.loads(STATE.read_text())
    except FileNotFoundError:
        state = {"reviewed": None, "observed": {}}
    previous = state["observed"]
    if args.review and current != previous:
        parser.error("Scan before acknowledging changes.")
    if args.review:
        state["reviewed"] = current
    print("Scan ID", token)
    for label, baseline in [("Since last scan", previous), ("Pending review", state["reviewed"])]:
        if baseline is None:
            print("Unreviewed baseline")
            baseline = {}
        changes = []
        for key in sorted(current.keys() | baseline.keys()):
            if key not in current:
                changes.append("deleted " + key)
            elif key not in baseline:
                changes.append("added " + key)
            elif current[key] != baseline[key]:
                changes.append("edited " + key)
        print(label, *(changes or ["no changes"]), sep="\n  ")
    state["observed"] = current
    STATE.parent.mkdir(exist_ok=True)
    with tempfile.NamedTemporaryFile("w", dir=STATE.parent, delete=False) as out:
        json.dump(state, out, indent=2, sort_keys=True)
        out.write("\n")
    os.replace(out.name, STATE)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, KeyError) as error:
        raise SystemExit(f"Design scan failed. Previous state preserved. {error}")
