# Changelog

## Unreleased

- A character can be deleted from the archive: right-click it in the character menu and choose Delete beside it. What only
  it could see is deleted, while guild, channel and Battle.net lines your other characters can also see stay.
  Logging in with it again adds it back.

## 1.7.0

- A Copy button under the archive's results opens them as plain text, selected for Ctrl+C (Cmd+C on a Mac):
  all of them, or the 500 around the line in view.
- The character menu stays inside the archive window when a long channel name is picked: the channel filter
  keeps to the room left of it and cuts the name off.

## 1.6.0

- A friend added in this game only (by character name, on Forever and retail) shows as a friend, with the
  gold mark and "Friend", their level, zone and note in the right-click menu and hover, not as a "Battle.net
  friend" named after their character. A Battle.net friend has to be on your Battle.net friends list.
- A Battle.net friend's right-click menu, hover and archived whispers name them by their BattleTag, as the
  friends list does.
- Right-clicking a Battle.net name (a Battle.net whisper, the friends list) shows the character the friend is
  on, its level and zone, and your note.

## 1.5.0

- With Daylight UI's chat, the archive window has the chat panel's own border and background, which can
  differ from Daylight UI's other windows, and its lines the font, size, outline, shadow and line spacing
  of the chat as it shows (Daylight UI's own chat box included).
- On a client in a language other than English or Chinese, ChatArchive's buttons (Yes, No, Accept, Cancel)
  are in English like the rest of its text, instead of in the client's language.

## 1.4.0

- The note of how many lines the game kept from the archive counts only the channels picked: with Whispers
  picked, only the whispers lost. A lost channel line counts for any channel picked, since the game hides
  which channel it was. Notes written before this version still count every line.
- In the archive, a Battle.net whisper shows the character the friend was on when it was sent, not the one
  they are on now. Whispers recorded before this version show the note alone, as before.

## 1.3.0

- The archive's results and the lists page have a scroll bar. The mouse wheel moves three lines, a page
  with Ctrl held, and to the oldest or newest line with Shift held.
- Clearing a search (its words or sender, or Reset) keeps the line you were looking at in view, now with
  every line before and after it.

## 1.2.0

- Community chat is kept too, as a channel named after the community.
- Click a channel's name in the archive to see that channel alone, and again to see every channel. The
  channel filter reads "Channel: all", "Channel: Trade" or "Channel: 2 picked".
- Battle.net whispers in chat show the character the friend is on, before your note.
- A Battle.net friend's characters you have seen them play stay marked when they are offline or on
  another character; their tooltip and menu say which character they are on now.
- Friend info and the lists in the guild's and communities' member menus.
- Lists page: tabs in the order good deeds, notes, blacklist, with a bar under the one shown; the window's
  buttons sit on its bottom bar, visible in the default UI too.
- Nameplate marks sit right after the name, Daylight UI's plates included, and keep working on plates the
  game reuses.

## 1.1.0

- Friends are marked after their name in chat and in the archive: a blue pair of figures for a Battle.net
  friend playing that character, a gold pair for a character on your friends list. Right-clicking the name
  (in Daylight UI's chat too) or hovering it (in the archive and the game's chat frame) shows the Battle.net
  account or "Friend", their level and zone, and your note on them.
- Battle.net whispers show the note you keep on that friend (Set Note in the friends list) beside their
  name, in chat and in the archive.
- Updated for retail 12.1.7.

## 1.0.2

- With Daylight UI, ChatArchive's windows take its window look (the archive, the note dialog, the share
  window and share offers), and the archive's lines use the font Daylight UI gives the chat. Without
  Daylight UI nothing changes.
- Chinese clients: channel lines in the archive end the name with "：" like the game's other lines, and
  the share item in a player's menu reads 「把名单分享给对方」.
- Traditional Chinese clients show the addon's Chinese name and description in the AddOns list.
- `/cha help` no longer drops the "r" of "raid" from its list of channels.

## 1.0.1

- Added compatibility with Daylight UI: the magnifying glass sits on its chat panel's top left corner,
  and the archive opens above the chat.
- When another UI hides the chat frame's button bar, the magnifying glass moves to the chat frame's
  top right corner.

## 1.0.0

First release, for retail, Mists of Pandaria Classic, Titan Reforged, Burning Crusade Classic Anniversary,
WoW Forever and Classic Era.

- Records the channels you pick (guild, officer, party, raid, instance, whispers, Battle.net whispers,
  say, yell, emotes, custom channels), kept across sessions.
- Search panel above the chat frame (magnifying-glass button, `/cha`): text, sender, channel and date
  filters; names and links work as in chat.
- Guild and channel chat shared between your characters in the same guild or channel; each server keeps
  its own history and message limit.
- Blacklist, good deeds and notes on players: added from a name, portrait or nameplate, or typed;
  marked in chat, in the archive and beside nameplates; recognised after a rename; race and class shown;
  each note dated with the character that wrote or changed it.
- Warning when a blacklisted player invites you or is in your group.
- Share lists with other ChatArchive users; the receiver confirms, and only the text travels.
- English and Simplified Chinese.
