"""Readies a release: the TOC's version and the changelog's "Unreleased" heading become the new version.

    python3 tools/release_prep.py 1.2.0            # writes ChatArchive/ChatArchive.toc and CHANGELOG.md
    python3 tools/release_prep.py 1.2.0 --check    # says what would change, writes nothing

Refuses a version that is not x.y.z or not above the TOC's, and a changelog with no notes under
"## Unreleased". The publish workflow runs it, then commits both files and tags the commit.
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
TOC = ROOT / "ChatArchive" / "ChatArchive.toc"
CHANGELOG = ROOT / "CHANGELOG.md"


def fail(message):
    print("release_prep: " + message, file=sys.stderr)
    sys.exit(1)


def parse(version):
    return tuple(int(part) for part in version.split("."))


def main(args):
    check = "--check" in args
    versions = [a for a in args if a != "--check"]
    if len(versions) != 1 or not re.fullmatch(r"\d+\.\d+\.\d+", versions[0]):
        fail("give the version as x.y.z")
    version = versions[0]

    toc = TOC.read_text(encoding="utf-8")
    current = re.search(r"^## Version:[ \t]*(\d+\.\d+\.\d+)[ \t]*$", toc, re.M)
    if not current:
        fail("no ## Version: x.y.z in the TOC")
    if parse(version) <= parse(current.group(1)):
        fail(f"{version} is not above the TOC's {current.group(1)}")

    log = CHANGELOG.read_text(encoding="utf-8")
    unreleased = re.search(r"^## Unreleased[ \t]*\n(.*?)(?=^## |\Z)", log, re.M | re.S)
    if not unreleased or not unreleased.group(1).strip():
        fail("CHANGELOG.md has no notes under ## Unreleased")

    new_toc = toc[:current.start(1)] + version + toc[current.end(1):]
    new_log = log[:unreleased.start()] + f"## {version}\n" + log[unreleased.start(1):]
    print(f"TOC: ## Version: {current.group(1)} -> {version}")
    print(f"CHANGELOG.md: ## Unreleased -> ## {version}")
    if not check:
        TOC.write_text(new_toc, encoding="utf-8")
        CHANGELOG.write_text(new_log, encoding="utf-8")


if __name__ == "__main__":
    main(sys.argv[1:])
