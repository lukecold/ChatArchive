# ChatArchive (聊天档案)

A World of Warcraft addon that keeps the chat you choose across sessions and lets you find it again. It
depends on the game alone: no libraries, no other addons.

One TOC lists every current client: retail 12.1.5 (`120105`), Mists of Pandaria Classic 5.5.4 (`50504`),
Titan Reforged 3.80.2 (`38002`), Burning Crusade Classic Anniversary 2.5.6 (`20506`), WoW Forever 1.60.1
(`16001`) and Classic Era 1.15.9 (`11509`). It has been played on Forever only. On the others it is
checked against Blizzard's interface source (`tools/check_api.py`) and against the test client's models of
how they differ.

- **Records** guild, officer, party, raid (and raid warnings), instance, whispers sent and received,
  Battle.net whispers, say, yell, optional emotes, and every numbered or custom channel. Each kind and each
  channel can be switched off in the settings.
- **Finds** messages by text (every word must appear, links and colour codes ignored), sender, channel and a
  from/to date range, for one character at a time: the archive is shared by the account, the window shows the
  logged-in character's chat, and a dropdown switches to any other character's.
- **Shows** results in its own window that behaves like the chat frame: left-click a name to whisper,
  right-click for the player menu, Shift-click to insert, item/quest/achievement links open and show
  tooltips, `[公会]`-style channel tags open that channel.

Your chat frame is left as it is. A magnifying-glass button on its button bar (above the chat menu
button, fading with the bar) opens a search panel docked on top of the chat tabs, as wide as the chat
frame; click it again or press Escape to close. You can drag the panel, and it docks again the next time it opens.
`/cha` and the addon compartment open the same panel, and `/cha` also searches directly:

```
/cha 副本 from:萨尔 in:guild after:2026-11-01 before:2026-11-20
```

`in:` takes `guild`, `officer`, `party`, `raid`, `instance`, `whisper`, `bn`, `say`, `yell`, `emote`,
`channel` (all numbered channels) or a channel's name (`in:交易`), and can repeat.

## Shared history

Guild, officer, channel and Battle.net chat is heard by every character of the account that is in the same
guild or channel, so it is stored once and shown in each such character's view: switch to an alt in the
same guild and its view includes the guild chat recorded while the main was online, which fills part of
the gaps an offline character leaves. Shared: guild and officer chat (same guild), custom channels (same
server), zone channels such as Trade (same server, faction and zone), and Battle.net whispers (they reach
the account). Say, yell, party, raid, instance chat and character whispers stay with the character that
heard them. A character joins a guild or channel's scope by being logged in while in it.

## Several servers

Each server's archive stands alone. A server is the realm, or on Forever, whose realm name is empty, the
realm id in the character's GUID (connected realms count as separate servers). Channel chat is shared only
between characters on the same server; a line heard before the client says which server it is stays with
its character. The message limit applies to each server, so a busy one never pushes another's history out,
and "Delete this server's history" leaves the others. A sender chat names without a realm is read with the
realm of the character that heard it. Battle.net whispers belong to the account: they have their own
limit and are not deleted with a server. The lists and the settings belong to the account too.

Channel lines recorded on Forever before servers were told apart move to their character's server once
that is known: when the character logs in, or from a line it said itself. Until then they stay with it.

## Lists

- **Marks in chat** come through Blizzard's sender-name filter (`ChatFrameUtil.AddSenderNameFilter`), which
  Blizzard runs securely and skips under chat lockdown.
- **Race and class.** An entry with a GUID shows the player's race and class, in the class colour, on the
  Lists page and on hover, as the client names them (`GetPlayerInfoByGUID`). They are kept on the entry
  once the client knows the player, so older entries fill in when it does. An entry typed by name has no
  GUID: adding it (or opening it for editing) sends an exact `/who` for the name, which the client allows
  only on a click or key press, and its answer fills in race and class. `/who` finds only online players
  of your own faction, and its answer names no GUID: the entry stays by name.
- **Good deeds.** Right-click a name, then "Note a good deed", or use the Good deeds tab of the Lists page
  (`/cha good`). Deeds collect under the player (newest first on hover), the name gets a green thumbs-up,
  and the same GUID / by-name rules as the blacklist apply. Good deeds never raise group warnings.
- **Notes.** For anything that belongs on neither list: right-click a name, then "Note something", or the
  Notes tab of the Lists page (`/cha note`). Notes collect like good deeds, under a blue memo mark, and
  never warn.
- Every reason, deed and note shows when it was written and by which of your characters, or, for a
  shared one, when it came and who sent it; once one of your characters changes it, also when and by
  which. Each row of the Lists page also says when the player was added (or came, shared) and when you
  last changed the entry: a note of yours written, a note changed or removed. Notes others share are not
  your changes.
- A listed player's right-click menu (and the [Edit] link on the Lists page) opens their notes for
  editing, one per line, newest first: Enter starts a line, Ctrl+Enter saves. An untouched line stays as
  it was, in any order. When a save removes as many lines as it adds, each new line changes the note it
  replaces; otherwise a changed or new line is a new note, today's, by the character logged in.
- A shared note that its sender changed arrives as a second note next to the one already held.
- Right-click the chat button to open the blacklist, good deeds or notes directly.
- **Nameplates.** A listed player's nameplate shows their marks left of the health bar, so on a PvP realm
  an enemy who killed you, or one who left you alone and helped with a hard mob, is recognised next time.
  Enemy players are added the same way, from their portrait's right-click menu (no share item there: addon
  whispers do not reach the other faction). Nameplates the client keeps from addons (as it does in some
  instances) and players whose identity it keeps secret show no mark.

## Sharing lists

Lists can be sent to another player who runs ChatArchive: the Share button on the Lists page (`/cha
share`), or "Share lists with this player" in a player's right-click menu, which fills in the name. The
share window lists every player and note of the three lists with a tick box each; a list's header ticks
all of it, a player ticks all their notes.

The chosen entries go as addon whispers (`C_ChatInfo.SendAddonMessage`, prefix `ChatArchive`): serialised
with `C_EncodingUtil` (CBOR, deflate, base64), in parts of 230 characters, paced and retried when the
client throttles. The receiver sees ChatArchive's own window listing every player and note in the share,
as plain text, and merges only on Accept; closing the window declines. It is not a StaticPopup, so shares
never take the few popup slots the game needs. The sender is told accepted, declined, busy (a share of
theirs is still waiting there), or that no answer came within three minutes of the last part; only the
recipient's answer counts.

Only the players and the notes' text travel. The receiver dates each new entry and note the day it came
and credits it to the player who sent it, whom the server names: a note A wrote, shared by B to C, reads
"shared by B" at C, like B's own. Who wrote a note first, its dates and the sender's changes are not
sent, so no one can pass a note off as someone else's, and editing a saved file to forge a writer gains
nothing. A note whose text (as it reads after cleaning) is already held is not added again, so notes
passed around come back once. A player whose name the receiver holds for another GUID is left out
(entries are keyed by name). An entry someone shares about one of your own characters (known by the GUID
each character leaves at login, or by name where a line has no GUID) is listed, so you can read or remove it, but shows no mark in
chat, in the archive, on hover or on a nameplate.

What arrives is treated as untrusted: raw fields over their size are refused before any pattern runs,
colour codes, links, textures and tokens are stripped, names with colons, malformed GUIDs and unknown
lists are dropped, and a share is at most 60 parts and 200 KB unpacked. Both ends use
the same limits (300 players, 200 notes each, 500 characters a note), so the sender refuses what the
receiver would drop. Shares from a blacklisted player are ignored, as are a declined sender's for a
minute; one share per sender, and five in all, wait at a time.
- **Blacklist.** Right-click a player's name (in chat, the archive, or a unit frame) → "Add to blacklist"
  and give a reason, or open the Blacklist tab of the Lists page (title bar button "Lists", `/cha black`) and type any name: names
  from the archive, friends and the group are offered as you type, and a name never seen works too. The
  page lists everyone with a remove link. The list is shared by the account. Blacklisted names get a black cross in chat and in
  the archive, and hovering the name shows the reason. Players are recognised by GUID first, so a renamed
player is still marked, and the mark, the tooltip and the group warning name the name they were
blacklisted under. A player right-clicked in chat, on a unit frame or in the
archive is blacklisted by GUID, so a rename doesn't lose them and someone else taking the name isn't
marked: archive lines keep the GUID that spoke them and their name links carry it
(`player:Name:0:0:<GUID>`), and a right-click there opens Blizzard's player menu with it. A name typed on
the Lists page, or a line recorded before GUIDs were kept, is blacklisted by name and never tied to a
GUID: the page and the dialog warn that a renamed player will be missed and whoever holds the name later
may be marked instead. When one of them invites you, or is in your
  party or raid, a warning in the middle of the screen (ChatArchive's own, so Blizzard's raid-warning frame stays untouched), a sound and a chat line say so (once per stay in the group).
  Under chat lockdown names can't be marked; the group warning still works when unit names are readable.

## What the client does not allow

- **Restricted chat cannot be kept.** During an encounter, a Mythic+ run or a PvP match, and on
  communication-restricted maps (dungeons, raids), the client hands chat to addons as secret values, and
  secrets become `nil` when SavedVariables are written. ChatArchive never touches them; it records one line
  saying how many messages went unrecorded.
- **History is written on logout, disconnect or `/reload`.** A client crash loses the session's messages.
- **Battle.net names are session tokens.** The BattleTag is stored instead and mapped back to the friend's
  current account when results are shown, so the name stays clickable while you are still friends.
  The sender filter matches the BattleTag (`from:Friend`), not the Real ID name shown, which addons only
  see as a token.
- **Names are stored as the chat event sends them** ("First Surname" on Forever, "Name-Realm" elsewhere),
  because that is what the chat frame's own player links use. Lists, sharing and the sender filter
  compare names in one form: on clients with realms, "Name-Realm", with your own realm added where a name
  comes without one.
- **Guild chat said while you were offline can't be recovered.** The server keeps guild chat in the
  guild's club streams, but hands its text to addons only as protected-string tokens (`|K…|k`), which the
  client resolves when drawing and Lua never sees in plain text. Only what arrives while you are online
  is archived.
- **Community (club) chat** reaches addons only as tokens and is not recorded.

## Storage

One account-wide table, `ChatArchiveDB`, holds compact rows with interned names. It keeps 100,000
messages per server by default (settings: count and age limits). The whole archive, every server's, is
loaded at login, so very large limits, or many servers, make logins slower.

## Prior art (researched before building)

On WoW Forever, as of November 2026:

- [WIM 3](https://www.curseforge.com/wow/addons/wim-3): the closest. It has a history viewer with clickable
  links and text search, but no sender filter inside a channel and no arbitrary date range.
- [Elephant](https://www.curseforge.com/wow/addons/elephant): logs every channel, including Battle.net
  and custom channels, but has no search.
- [Hearsay](https://www.curseforge.com/wow/addons/hearsay): has good search, but no Battle.net whispers,
  no custom channels, and its item links can't be clicked.
- [GudaChat](https://www.curseforge.com/wow/addons/gudachat) and
  [Chattynator](https://www.curseforge.com/wow/addons/chattynator): don't record numbered or custom
  channels.
- Prat, ElvUI: only replay recent lines into the chat frame.

Links that open a Blizzard window (community invites, group finder, talents, calendar, store ...) can't be
followed from an addon's frame: the client refuses with an "only available to the Blizzard UI" dialog. The
archive posts such a link again in the chat frame, where a click opens it.

## Translating

All text is in `ChatArchive/Locale.lua`, grouped by where it appears (search window, settings, lists,
menus, tooltips, chat messages, warnings). Copy the `enUS` table into `translations` under the client's
`GetLocale()` code and translate the values; keys a translation leaves out are shown in English. The name
and description in the AddOns list are `## Title-xxXX` and `## Notes-xxXX` in `ChatArchive.toc`.

## Development

What each task needs (players need nothing but the addon folder):

| Task | Needs |
|---|---|
| Tests: `luajit tests/test_chatarchive.lua` | LuaJIT |
| Release zip: `python3 tools/package.py` writes `dist/ChatArchive-<version>.zip` | Python 3 (standard library) |
| API audit: `python3 tools/check_api.py <ui-forever> <ui-live> ...` | Python 3, LuaJIT, a checkout of each client's interface source |
| Redraw the list marks: `python tools/make_icons.py` | Pillow, macOS (the thumb is the Apple Color Emoji glyph) |

```
luajit tests/test_chatarchive.lua
TZ=America/New_York luajit tests/test_chatarchive.lua                 # a date range across a DST change
CHATARCHIVE_DIR=/path/to/unzipped/ChatArchive luajit tests/test_chatarchive.lua   # test a release zip
```

`tools/check_api.py` takes a checkout of each client's interface source (Gethe/wow-ui-source: branches
`forever`, `live`, `classic`, `classic_titan`, `classic_anniversary`, `classic_era`; its docstring has the
commands). For every client it finds each Blizzard global, API, method, template, font, event, menu,
atlas and texture the addon uses, so nothing it relies on comes from another addon, and checks that the
TOC lists the client's interface version. Across clients it compares how each function, API and event is
called, and fails on any difference that is not reviewed in the script. Run it again on new client builds.

Releases: `tools/package.py` checks that every file the TOC lists and every list mark exists, then zips the
`ChatArchive` folder alone. `.pkgmeta` does the same for CurseForge's packager when the project is built
from a repository. `CURSEFORGE.md` is the project description; `CHANGELOG.md` the release notes.

The tests load the addon into a fake client (`tests/fake_wow.lua`) that models events, timers, the
Blizzard link helpers, `/reload` and secret values that error on any use. It models Forever, and, for the
tests marked `[retail]` and `[classic]`, the differences the audit found: names with realms, the invite
event's arguments, the chat bar's layout and the item tooltip. They can't show the
real menus or tooltips, so check those in game after a change.

## Licence

ChatArchive is free software: you can redistribute it and/or modify it under the terms of the
[GNU General Public License](LICENSE) as published by the Free Software Foundation, either version 3 of
the License, or (at your option) any later version. It is distributed in the hope that it will be useful,
but without any warranty; see the licence for details. The release zip carries the licence.
