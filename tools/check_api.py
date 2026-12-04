"""Checks ChatArchive against the interface source of each client it supports, so the addon depends on the
game alone and runs the same on every client.

For every tree given it checks that every Blizzard global, API, template, font, event, menu, atlas and
texture the addon uses exists there, and that the TOC's ## Interface list names the tree's version. With
several trees it also compares how each function, API and event is called: a difference not in REVIEWED
(arguments in other places, not just more of them at the end) fails the check.

    git clone --filter=blob:none --sparse --depth 1 -b <branch> https://github.com/Gethe/wow-ui-source.git ui-<branch>
    git -C ui-<branch> sparse-checkout set Interface/AddOns
        (branches: forever, live, classic, classic_titan, classic_anniversary, classic_era)
    luajit is needed to list the globals the addon reads.
    python3 tools/check_api.py ui-forever ui-live ...     (-v lists every name, with where it is defined)

Exits 1 when anything is missing or differs unreviewed.
"""
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
ADDON = ROOT / "ChatArchive"

LUA_BUILTINS = {
    "_G", "date", "error", "ipairs", "math", "next", "pairs", "pcall", "print", "select", "setmetatable",
    "string", "table", "time", "tonumber", "tostring", "type", "unpack",
    # WoW's additions to Lua.
    "hooksecurefunc", "issecretvalue", "tinsert", "wipe",
}
# Defined by the client in C or by its GlobalStrings, which the interface source does not contain.
CLIENT_GLOBALS = {"ACCEPT", "CANCEL", "YES", "NO"}
OWN = {"ChatArchiveDB", "ChatArchiveFrame", "ChatArchive_OnAddonCompartmentClick", "SLASH_CHATARCHIVE1",
       "SLASH_CHATARCHIVE2"}
# Names the addon uses only after checking that they exist.
OPTIONAL = {
    "RegionalUniqueNamesEnabled": "Forever only; elsewhere names carry a realm (Store.RealmNames)",
    "ItemRefSetHyperlink": "mainline clients only; classic ones get SetHyperlink",
    "C_NameUtil": "Forever only, for surnames in a /who query; elsewhere the name goes as it is",
    "C_NameUtil.ReplaceSurnameSeparatorWithLinkSeparator": "Forever only, as C_NameUtil",
    "DaylightUI": "another addon's plugin API (Daylight UI), used when it is loaded",
    "C_FriendList.IsLegacyFriendSystemEnabled": "mainline clients only; classic ones always have the friends list",
}
# Differences between clients in how something is called, and how the addon copes with each.
REVIEWED = {
    "event:PARTY_INVITE_REQUEST": "Forever inserts isCrossShard before the inviter's GUID; Social takes the "
                                  "GUID by its form from arguments 7 and 8",
}


def addon_globals():
    names = set()
    for path in sorted(ADDON.glob("*.lua")):
        # Constants in the listing can hold raw bytes that are not UTF-8 on their own.
        listing = subprocess.run(["luajit", "-bl", str(path)], capture_output=True, check=True).stdout
        listing = listing.decode("utf-8", "replace")
        names.update(re.findall(r'GGET\s.*;\s+"([^"]+)"', listing))
    return names - LUA_BUILTINS - CLIENT_GLOBALS - OWN


def addon_sources():
    return "\n".join(p.read_text(encoding="utf-8") for p in sorted(ADDON.glob("*.lua")))


def index(ui):
    """Every name the interface defines: API documentation, Lua definitions and XML names."""
    api, defined = {}, {}
    for path in ui.rglob("*.lua"):
        text = path.read_text(encoding="utf-8", errors="replace")
        rel = str(path.relative_to(ui))
        if "APIDocumentationGenerated" in rel:
            namespace = re.search(r'Namespace = "([^"]+)"', text)
            prefix = namespace.group(1) + "." if namespace else ""
            for name in re.findall(r'^\t\t\tName = "([^"]+)",\n\t\t\tType = "Function"', text, re.M):
                api.setdefault(prefix + name, rel)
            for name in re.findall(r'LiteralName = "([^"]+)"', text):
                api.setdefault("event:" + name, rel)
            continue
        for name in re.findall(r'^\s*function\s+([A-Za-z_][\w.:]*)\s*\(', text, re.M):
            defined.setdefault(name.replace(":", "."), rel)
        for name in re.findall(r'^([A-Za-z_][\w.]*)\s*=', text, re.M):
            defined.setdefault(name, rel)
        for name in re.findall(r'^\t*([A-Z_][A-Z0-9_]*)\s*=', text, re.M):
            defined.setdefault(name, rel)
    for path in ui.rglob("*.xml"):
        text = path.read_text(encoding="utf-8", errors="replace")
        for name in re.findall(r'\bname="([A-Za-z_][\w]*)"', text):
            defined.setdefault(name, str(path.relative_to(ui)))
    return api, defined


def find(name, api, defined):
    return api.get(name) or defined.get(name)


def checks_of(source):
    checks = []
    for name in sorted(addon_globals()):
        checks.append(("global", name))
    for name in sorted(set(re.findall(r'\b((?:C_[A-Za-z]+|MenuUtil|Menu|ChatFrameUtil|RaidWarningUtil)\.[A-Za-z0-9]+)', source))):
        checks.append(("api", name))
    for name in sorted(set(re.findall(r'CreateFrame\("[A-Za-z]+",[^)]*"([A-Za-z0-9]+Template)"\)', source))):
        checks.append(("template", name))
    for name in sorted(set(re.findall(r'"((?:GameFont|ChatFont)[A-Za-z]+)"', source))):
        checks.append(("font", name))
    # Events: registered directly or from lists of names (CHAT_MSG_*, the level sources).
    event_like = re.compile(r'^(CHAT_MSG_|PLAYER_|UNIT_|GROUP_|PARTY_|GUILD_|CLUB_|FRIENDLIST_|WHO_|NAME_PLATE_|UPDATE_|ADDON_)')
    for name in sorted({n for n in re.findall(r'"([A-Z][A-Z_]+)"', source) if event_like.match(n)}):
        checks.append(("event", name))
    for name in sorted(set(re.findall(r'"(MENU_UNIT_[A-Z_]+)"', source))):
        checks.append(("menu", name))
    for name in sorted(set(re.findall(r'SetAtlas\("([^"]+)"\)', source))):
        checks.append(("atlas", name))
    for name in sorted(set(re.findall(r'"(Interface\\\\[^"]+)"', source))):
        checks.append(("texture", name.replace("\\\\", "\\")))
    # Methods called on frames, menus and tooltips, less the addon's own.
    own = set(re.findall(r'function\s+[\w.]+[:.]([A-Za-z]\w*)\s*\(', source))
    for name in sorted(set(re.findall(r':([A-Z]\w*)\(', source)) - own):
        checks.append(("method", name))
    return checks


class Tree:
    def __init__(self, path):
        self.path = pathlib.Path(path).resolve()
        self.api, self.defined = index(self.path)
        self.text = all_text(self.path)
        self.label = str(path)
        self.docs = [p.read_text(encoding="utf-8", errors="replace")
                     for p in self.path.rglob("*.lua") if "APIDocumentationGenerated" in str(p)]

    def where(self, kind, name):
        if kind == "event":
            return self.api.get("event:" + name)
        if kind == "menu":
            short = name[len("MENU_UNIT_"):]
            return "RegisterMenu" if re.search(r'RegisterMenu\("%s"' % short, self.text) else None
        if kind == "method":
            if re.search(r'^\s*function\s+[\w.]+:%s\s*\(' % name, self.text, re.M):
                return "mixin"
            # Widget methods are documented with the widget's API, alongside the C functions.
            if any('Name = "%s",\n\t\t\tType = "Function"' % name in doc for doc in self.docs):
                return "widget API"
            # Menu descriptions get theirs from a table of inserters.
            if re.search(r'^\s*%s\s*=\s*MenuUtil\.' % name, self.text, re.M):
                return "menu inserter"
            if re.search(r':%s\(' % name, self.text):
                return "client; Blizzard UI calls it"
            return None
        if kind in ("atlas", "texture"):
            text = self.text.lower()
            # XML writes paths with single backslashes, Lua with doubled ones.
            forms = {name.lower(), name.replace("\\", "\\\\").lower()}
            return "used by Blizzard" if any(form in text for form in forms) else None
        where = find(name, self.api, self.defined)
        if not where and any(key.startswith(name + ".") for key in self.api):
            where = "API namespace"
        if not where and re.search(r'(?<![\w.:])%s(?![\w])' % re.escape(name), self.text):
            # Not defined in the interface source: the client provides it (C functions, frames, tables).
            where = "client; used by Blizzard UI"
        return where

    def version(self):
        """The client's version from the tree's commit ("12.1.5 (70961)") and its ## Interface number."""
        out = subprocess.run(["git", "-C", str(self.path), "log", "-1", "--format=%s"], capture_output=True, text=True)
        match = re.match(r"(\d+)\.(\d+)\.(\d+) \(", out.stdout)
        if not match:
            return None, None
        major, minor, patch = (int(g) for g in match.groups())
        return match.group(0)[:-2], major * 10000 + minor * 100 + patch

    def signatures(self, kind, name):
        """Each way the tree defines the call: tuples of argument (and return) names; empty when undocumented."""
        if kind == "event":
            for doc in self.docs:
                m = re.search(r'LiteralName = "%s",(.*?)\n\t\t\},' % re.escape(name), doc, re.S)
                if m:
                    return {("payload",) + tuple(re.findall(r'Name = "(\w+)", Type', m.group(1)))}
            return set()
        found = set()
        pattern = re.compile(r'^function\s+%s\s*\(([^)]*)\)' % re.escape(name).replace(r"\.", r"[.:]"), re.M)
        for path in self.path.rglob("*.lua"):
            if "APIDocumentationGenerated" in str(path):
                continue
            text = path.read_text(encoding="utf-8", errors="replace")
            if name.split(".")[-1] not in text:
                continue
            for m in pattern.finditer(text):
                found.add(("args",) + tuple(a.strip() for a in m.group(1).split(",") if a.strip()))
        if found:
            return found
        namespace, _, function = name.rpartition(".")
        for doc in self.docs:
            if namespace and 'Namespace = "%s"' % namespace not in doc:
                continue
            if not namespace and "Namespace = " in doc and not re.search(r'Namespace = "",|Namespace = nil', doc):
                # Globals are documented in files without a namespace; a namespaced file has none of them.
                pass
            m = re.search(r'\t\t\{\n\t\t\tName = "%s",\n\t\t\tType = "Function",(.*?)\n\t\t\},' % re.escape(function), doc, re.S)
            if m:
                def fields(section):
                    s = re.search(r"\t\t\t%s =\n\t\t\t\{(.*?)\n\t\t\t\}," % section, m.group(1), re.S)
                    return tuple(re.findall(r'Name = "(\w+)", Type', s.group(1))) if s else ()
                return {("args",) + fields("Arguments"), ("returns",) + fields("Returns")}
        return set()


def compatible(a, b):
    """One way of calling is the other with more arguments or returns at the end."""
    if a[0] != b[0]:
        return True
    shorter, longer = sorted((a, b), key=len)
    return longer[:len(shorter)] == shorter


def main():
    verbose = "-v" in sys.argv[1:]
    trees = [Tree(p) for p in sys.argv[1:] if p != "-v"]
    if not trees:
        sys.exit(__doc__)
    checks = checks_of(addon_sources())
    failures = 0

    toc = (ADDON / "ChatArchive.toc").read_text(encoding="utf-8")
    listed = {int(v) for v in re.search(r"^## Interface:\s*(.+)$", toc, re.M).group(1).split(",")}
    for tree in trees:
        version, interface = tree.version()
        missing = []
        for kind, name in checks:
            where = tree.where(kind, name)
            if verbose:
                print("%s %s %s%s" % (tree.label, ("ok      " if where else "MISSING ") + kind.ljust(9), name,
                                         "  (" + where + ")" if where else ""))
            if not where and name not in OPTIONAL:
                missing.append("%s %s" % (kind, name))
        absent = [name for kind, name in checks if name in OPTIONAL and not tree.where(kind, name)]
        print("%-36s %-8s %d checked, %d missing%s" % (
            tree.label, version or "?", len(checks), len(missing),
            "; optional, absent: " + ", ".join(absent) if absent else ""))
        for item in missing:
            print("    MISSING " + item)
        failures += len(missing)
        if interface is None:
            print("    cannot tell the version from the tree's last commit")
            failures += 1
        elif interface not in listed:
            print("    ## Interface does not list %d" % interface)
            failures += 1

    if len(trees) > 1:
        print()
        for kind, name in checks:
            if kind not in ("global", "api", "event"):
                continue
            key = ("event:" if kind == "event" else "") + name
            per_tree = {tree.label: tree.signatures(kind, name) for tree in trees}
            ways = [w for ws in per_tree.values() for w in ws]
            if all(compatible(a, b) for a in ways for b in ways):
                continue
            if key in REVIEWED:
                print("differs, reviewed: %s: %s" % (key, REVIEWED[key]))
                continue
            failures += 1
            print("DIFFERS %s" % key)
            for label, ws in per_tree.items():
                for w in sorted(ws):
                    print("    %-36s %s(%s)" % (label, w[0], ", ".join(w[1:])))
    sys.exit(1 if failures else 0)


def all_text(ui):
    return "\n".join(p.read_text(encoding="utf-8", errors="replace") for p in ui.rglob("*") if p.suffix in (".lua", ".xml"))


if __name__ == "__main__":
    main()
