import argparse
from pathlib import Path
import re
from zipfile import ZIP_DEFLATED, ZipFile


ROOT = Path(__file__).resolve().parents[2]
ADDON = ROOT / "ForeverGearSwitcher"
TOC = ADDON / "ForeverGearSwitcher.toc"


def build_package(version: str, output: Path) -> None:
    if not version or "\n" in version or "\r" in version:
        raise ValueError("Version must be a non-empty single line")

    toc, replacements = re.subn(
        r"(?m)^## Version:.*$",
        lambda match: f"## Version: {version}",
        TOC.read_text(encoding="utf-8"),
    )
    if replacements != 1:
        raise ValueError("Expected exactly one Version field in the addon TOC")

    output.parent.mkdir(parents=True, exist_ok=True)
    with ZipFile(output, "w", compression=ZIP_DEFLATED) as archive:
        for path in sorted(ADDON.rglob("*")):
            if path.is_file():
                name = path.relative_to(ROOT).as_posix()
                if path == TOC:
                    archive.writestr(name, toc.encode("utf-8"))
                else:
                    archive.write(path, name)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Package the addon with a release version.")
    parser.add_argument("version")
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    build_package(args.version, args.output)
