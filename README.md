**English** · [简体中文](README.zh-CN.md)

# ChatArchive

**Download:** [CurseForge](https://www.curseforge.com/wow/addons/chatarchive) (also in the CurseForge app), or the zip of a
[GitHub release](https://github.com/lukecold/ChatArchive/releases).

Saves the chat you choose and lets you search it, with a blacklist, good deeds and notes on players marked
in chat and on nameplates.

Works on retail, Mists of Pandaria Classic, Titan Reforged, Burning Crusade Classic Anniversary, WoW Forever
and Classic Era (played on Forever only so far). Needs no libraries or other addons.

## Features

**Chat archive**
- Records the channels you pick: guild, officer, party, raid, instance, whispers, Battle.net whispers, say,
  yell, emotes, custom channels and communities.
- Search panel above the chat frame: filter by text, sender, channel and date; click a channel's name in a
  line to see that channel alone. Clearing a search keeps your place, with the lines around it.
- Scroll bar; the wheel moves three lines, a page with Ctrl, to the oldest or newest line with Shift.
- Copy: the results as plain text, ready for Ctrl+C.
- Delete a character you no longer play: right-click it in the character menu; shared guild and channel lines stay.
- Results work like chat: click a name to whisper, right-click for the player menu, Shift-click for `/who`.
- Guild and channel chat is shared between your characters in the same guild or channel.
- Each server keeps its own history and message limit.
- Works with Daylight UI: docks to its chat, and its windows take Daylight UI's look.

**Player lists**
- Blacklist, good deeds and notes: right-click a name, portrait or nameplate, or type a name.
- Marks next to names in chat, in the archive and on nameplates.
- A warning when a blacklisted player invites you or is in your group.
- Players are recognised after a rename; race and class are shown.
- Each note shows when and by which of your characters it was written or changed.

**Friends**
- A mark after Battle.net and in-game friends' names in chat and in the archive, kept on a Battle.net
  friend's characters while they are offline; right-click or hover the name for who they are, the
  character they are on, their level, zone and your note.
- Battle.net whispers show the character the friend is on and your note on them beside their name; in the
  archive, the character they were on then.

**Sharing**
- Send lists to friends who use ChatArchive; they confirm before anything is added.
- Only the text is sent, credited to the sender.

## Usage

```
/cha                    open the panel (or click the magnifying glass on the chat frame)
/cha dungeon from:Thrall in:guild after:2026-11-01 before:2026-11-20
/cha black|good|note    open a list
/cha share              share lists
```

## Limits

- The game hides chat from addons in boss fights, Mythic+, PvP matches, dungeons and raids; the archive
  notes how many lines were missed, counting only the channels picked.
- Guild chat from while you were offline can't be fetched.
- History is saved on logout or `/reload`; a crash loses the session.

## Development

- Tests: `luajit tests/test_chatarchive.lua`
- Release zip: `python3 tools/package.py`
- API audit against each client's interface source: `python3 tools/check_api.py <checkouts>`
- Release: write the notes under `## Unreleased` in `CHANGELOG.md`, then run the **publish** workflow
  (Actions → publish → Run workflow) with the version. It sets the TOC's version and the changelog's
  heading, commits, tags `v<version>`, tests, packages and uploads to CurseForge and GitHub Releases.
- Translations: all text is in `ChatArchive/Locale.lua`.

## Licence

GPL-3.0-or-later, see [LICENSE](LICENSE).
