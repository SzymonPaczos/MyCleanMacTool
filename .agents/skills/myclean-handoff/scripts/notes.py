"""Append and read small, project-scoped notes for trusted local agents."""
import argparse
import json
import os
from datetime import datetime, timezone
from pathlib import Path
import re
import sys
import tempfile
from uuid import uuid4


def slug(value):
    if not re.fullmatch(r"[a-z0-9][a-z0-9_-]{0,62}", value):
        raise argparse.ArgumentTypeError("Użyj 1–63 znaków a-z, 0-9, _ lub -, zaczynając od litery lub cyfry.")
    return value


def folder(root, project, create):
    for name in ("projects", project, "messages"):
        root = root / name
        if root.is_symlink():
            raise ValueError("Katalog wiadomości nie może prowadzić przez dowiązanie.")
        if create:
            root.mkdir(mode=0o700, exist_ok=True)
    return root


def publish(directory, note):
    with tempfile.NamedTemporaryFile(mode="w", dir=directory, encoding="utf-8", delete=False) as out:
        path = Path(out.name)
        try:
            json.dump(note, out, ensure_ascii=False, indent=2)
            out.write("\n")
            out.flush()
            os.fsync(out.fileno())
        except Exception:
            out.close()
            path.unlink(missing_ok=True)
            raise
    try:
        # Publish only complete records. Distinct filenames allow parallel writers.
        os.replace(path, directory / (note["id"] + ".json"))
    finally:
        path.unlink(missing_ok=True)


def read_notes(directory, project):
    notes = []
    if not directory.exists():
        return notes
    for path in directory.iterdir():
        if path.suffix != ".json":
            continue
        if path.is_symlink() or not path.is_file() or path.stat().st_size > 65536:
            raise ValueError(f"Nie można bezpiecznie odczytać wpisu {path.name}")
        note = json.loads(path.read_text(encoding="utf-8"))
        if (not isinstance(note, dict) or note.get("version") != 1
                or note.get("id") != path.stem or note.get("project") != project
                or note.get("kind") not in ("note", "hold", "done")
                or not all(isinstance(note.get(k), str) and note[k].strip()
                           for k in ("created", "author", "task", "message"))
                or (note["kind"] != "note" and not note.get("resource"))):
            raise ValueError(f"Niespójny wpis {path.name}")
        notes.append(note)
    return sorted(notes, key=lambda n: (n["created"], n["id"]))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="action", required=True)
    commands.add_parser("list").add_argument("project", type=slug)
    add = commands.add_parser("add")
    add.add_argument("project", type=slug)
    add.add_argument("--author", type=slug, required=True)
    add.add_argument("--task", type=slug, required=True)
    add.add_argument("--kind", choices=("note", "hold", "done"), default="note")
    add.add_argument("--resource", type=slug)
    args = parser.parse_args()
    root = Path(os.environ.get("MYCLEAN_WORKSPACE") or Path.home() / "MyCleanWorkspace").expanduser()
    if not root.is_absolute() or root.is_symlink():
        parser.error("Wybierz bezwzględną ścieżkę do lokalnego katalogu bez dowiązania.")
    if args.action == "list":
        result = read_notes(folder(root, args.project, False), args.project)
    else:
        if args.kind != "note" and not args.resource:
            parser.error("Wpis hold lub done wymaga --resource.")
        message = sys.stdin.read(4001)
        if not message.strip() or len(message) > 4000:
            parser.error("Podaj przez stdin wiadomość o długości do 4000 znaków.")
        root.mkdir(parents=True, mode=0o700, exist_ok=True)
        result = dict(version=1, id=uuid4().hex, project=args.project,
                      created=datetime.now(timezone.utc).isoformat(timespec="microseconds"),
                      author=args.author, task=args.task, kind=args.kind,
                      resource=args.resource, message=message.strip())
        publish(folder(root, args.project, True), result)
    print(json.dumps(result, ensure_ascii=False))


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError) as exc:
        sys.exit(f"Błąd notatek MyClean: {exc}")
