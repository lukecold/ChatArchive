"""Builds the release zip CurseForge expects: one top-level ChatArchive folder holding the addon.

    python3 tools/package.py            -> dist/ChatArchive-<version>.zip

Standard library only. Before zipping it checks that every file the TOC lists, and every texture the
code points at, is in the folder, and leaves out anything that is not part of the addon.
"""
import pathlib
import re
import sys
import zipfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
ADDON = ROOT / "ChatArchive"
DIST = ROOT / "dist"
SHIPPED = {".lua", ".toc", ".tga", ".blp", ".xml"}


def fail(message):
    print("package: " + message, file=sys.stderr)
    sys.exit(1)


def main():
    toc = (ADDON / "ChatArchive.toc").read_text(encoding="utf-8")
    version = re.search(r"^## Version:\s*(\S+)", toc, re.M)
    if not version:
        fail("no ## Version in ChatArchive.toc")
    listed = [line.strip() for line in toc.splitlines() if line.strip() and not line.startswith("#")]
    for name in listed:
        if not (ADDON / name).is_file():
            fail("ChatArchive.toc lists %s, which is missing" % name)

    source = "\n".join(p.read_text(encoding="utf-8") for p in ADDON.glob("*.lua"))
    for icon in re.findall(r'icon = "([A-Za-z]+)"', source):
        if not (ADDON / "Media" / (icon + ".tga")).is_file():
            fail("Media/%s.tga is missing" % icon)

    files = sorted(p for p in ADDON.rglob("*") if p.is_file() and p.suffix.lower() in SHIPPED)
    lua_files = {p.name for p in files if p.suffix == ".lua"}
    unlisted = lua_files - set(listed)
    if unlisted:
        fail("Lua files the TOC does not load: %s" % ", ".join(sorted(unlisted)))

    licence = ROOT / "LICENSE"
    if not licence.is_file():
        fail("LICENSE is missing: the GPL asks for it in every copy")

    DIST.mkdir(exist_ok=True)
    target = DIST / ("ChatArchive-%s.zip" % version.group(1))
    with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as archive:
        for path in files:
            archive.write(path, pathlib.Path("ChatArchive") / path.relative_to(ADDON))
        archive.write(licence, "ChatArchive/LICENSE")
    print(target)
    for path in files:
        print("  ChatArchive/" + str(path.relative_to(ADDON)))
    print("  ChatArchive/LICENSE")


if __name__ == "__main__":
    main()
