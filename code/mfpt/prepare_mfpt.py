"""Verify the MFPT v1 download and stage the 20 benchmark recordings."""

import argparse
import csv
import hashlib
import shutil
import tempfile
from pathlib import Path, PurePosixPath
from zipfile import BadZipFile, ZipFile


def prepare(archive, output):
    manifest_path = Path(__file__).with_name("mfpt_v1_recordings.csv")
    with manifest_path.open(encoding="utf-8", newline="") as stream:
        records = list(csv.DictReader(stream))

    names = [PurePosixPath(row["archive_member"]).name for row in records]
    if len(records) != 20 or len(set(names)) != 20:
        raise ValueError("The bundled MFPT inventory must identify 20 unique recordings.")
    if output.exists() or output.is_symlink():
        raise ValueError(f"Choose a new destination. Already exists: {output}")
    if not output.parent.is_dir():
        raise ValueError(f"Create the destination's parent directory first: {output.parent}")

    with ZipFile(archive) as download:
        members = {}
        expected = {row["archive_member"] for row in records}
        for entry in download.infolist():
            if entry.filename in expected:
                if entry.filename in members:
                    raise ValueError(f"Duplicate recording in the archive: {entry.filename}")
                members[entry.filename] = entry

        with tempfile.TemporaryDirectory(prefix=".mfpt-", dir=output.parent) as temporary:
            staged = Path(temporary) / "raw_data"
            staged.mkdir()
            for row, name in zip(records, names):
                member = row["archive_member"]
                entry = members.get(member)
                if entry is None or entry.file_size != int(row["bytes"]):
                    raise ValueError(f"Missing recording or unexpected file size: {member}")

                target = staged / name
                with download.open(entry) as source, target.open("wb") as destination:
                    shutil.copyfileobj(source, destination)
                with target.open("rb") as stream:
                    digest = hashlib.file_digest(stream, "sha256").hexdigest()
                if digest != row["sha256"]:
                    raise ValueError(f"SHA-256 mismatch: {member}")

            if output.exists() or output.is_symlink():
                raise ValueError(f"The destination appeared during preparation: {output}")
            staged.rename(output)

    return len(records)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path, help="MFPT dataset version 1 ZIP from Kaggle")
    parser.add_argument("output", type=Path, help="new directory for the verified MAT files")
    args = parser.parse_args()
    try:
        count = prepare(args.archive, args.output)
    except (OSError, ValueError, BadZipFile, RuntimeError) as error:
        parser.exit(1, f"MFPT preparation failed: {error}\n")
    print(f"Verified and prepared {count} MFPT recordings in {args.output}")


if __name__ == "__main__":
    main()
