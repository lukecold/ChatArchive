# ChatArchive

**Never lose a conversation again.** ChatArchive keeps the chat you choose across sessions and
characters, and finds any of it in seconds.

## Features

- **Records what you choose**: guild, officer, party, raid, instance, whispers, Battle.net whispers, say,
  yell, emotes and every numbered or custom channel. Each type and each channel can be switched off.
- **Search right from the chat frame**: click the magnifying glass on the chat frame's button bar (or type
  `/cha`). A panel opens above your chat tabs, as wide as your chat frame. Filter by text, sender,
  channel and date range.
- **Works like the chat frame**: click a name to whisper, right-click for the player menu, hover item,
  quest and achievement links for tooltips.
- **Shared between your characters**: guild and channel chat heard by one character shows up for your
  other characters in the same guild or channel, stored once. Battle.net whispers reach every character.
  Say, party and whispers stay with the character that heard them; the window shows one character at a time.
- **Several servers, kept apart**: each server's history stands alone, with its own message limit;
  deleting history clears only the server you are on.
- **Blacklist**: right-click a name, "Add to blacklist", give a reason. Blacklisted players get a black
  cross next to their name, the reason on hover, and a warning when they invite you or are in your group.
  They are recognised even after a rename.
- **Good deeds**: note what helpful players did for you; a green thumbs-up marks them.
- **Notes**: for everything in between, note anything worth remembering about a player; a blue memo marks
  them, the notes show on hover.
- Listed players show their race and class.
- Every reason, deed and note shows the day it was written and which of your characters wrote it, and
  when and by whom it was last changed; the Lists page shows when each player was added and last changed.
- Right-click a listed player to edit what you wrote (one note per line), or use [Edit] on the lists.
- Right-click the magnifying glass to open the blacklist, good deeds or notes directly.
- **Marks on nameplates**: listed players show their marks beside their health bar. On a PvP realm,
  right-click an enemy's portrait to note who killed you, or who helped instead, and spot them next time.
- **Share lists** with friends who run ChatArchive: tick which players and which notes to send. They
  are asked before anything is added; what you receive is marked with who sent it and the day it came.
- Command line search: `/cha dungeon from:Name in:guild after:2026-11-01 before:2026-11-20`

## Game versions

Retail, Mists of Pandaria Classic, Titan Reforged, Burning Crusade Classic Anniversary, WoW Forever and
Classic Era. It has been played on WoW Forever; on the others it is checked against Blizzard's interface
code. Please report anything that looks wrong on your client.

## What Blizzard does not allow

- During boss encounters, Mythic+ and PvP matches, and in dungeons and raids, the game hides chat from
  addons. Those messages can't be recorded; ChatArchive notes how many were missed.
- Guild chat from while you were offline can't be fetched: the server hands it to addons only in a form
  they cannot read.
- History is saved on logout or `/reload`. A game crash loses the current session.

## Licence

Free software under the GNU General Public License v3.0 or later.

## Languages

English and Simplified Chinese. Every piece of text is in `Locale.lua`, grouped by where it appears;
translations are welcome.

---

# 聊天档案

**再也不会找不到聊过的话。** 聊天档案跨会话、跨角色保存你选择的聊天，几秒钟就能找到。

## 功能

- **按需记录**：公会、官员、小队、团队、副本、密语、战网密语、说、大喊、表情，以及所有编号频道和自定义频道，每一类、每个频道都可以单独关闭。
- **在聊天框上直接搜索**：点聊天框按钮栏上的放大镜（或输入 `/cha`），聊天标签上方弹出和聊天框同宽的面板，可按关键词、发言人、频道和日期筛选。
- **和聊天框一样好用**：左键名字密语，右键打开玩家菜单，物品、任务、成就链接可以悬停查看。
- **多角色共享**：一个角色在公会或频道里记下的聊天，同公会、同频道的其他角色也能看到，只存一份；战网密语全账号可见。说、小队、密语只属于当时在场的角色；窗口一次只看一个角色。
- **多个服务器互不影响**：每个服务器的记录各自独立，条数上限按服务器分别计算；删除记录只删当前服务器。
- **黑名单**：右键名字选"加入黑名单"并写原因，对方名字旁会出现黑叉，悬停可看原因；对方邀请你或在你队伍里时会弹出警告。改名后也能认出。
- **好人记录**：记下谁帮过你，名字旁显示绿色大拇指。
- **记事**：不够拉黑、也算不上好事的事情，也可以记下来，名字旁显示蓝色便签，悬停可看。
- 名单上的玩家显示种族和职业。
- 每条原因、好事和记事都标明是哪天、由你的哪个角色记下的，修改过的还标明哪天由谁修改；名单页显示每个人的加入日期和最后修改日期。
- 已记录的人右键可以编辑（一行一条），名单页每行也有[编辑]。
- 右键放大镜可直接打开黑名单、好人或记事。
- **血条标记**：名单上的玩家，血条旁会显示对应标记。在 PvP 服务器上，右键敌对玩家的头像就能记下谁杀了你、谁没动手反而帮你打了怪，下次遇到一眼认出。
- **分享名单**：发给同样装了聊天档案的朋友，可以勾选分享哪些人、哪几条记录。对方确认后才会合并，收到的记录标明是谁分享的、哪天收到的。
- 命令搜索：`/cha 副本 from:名字 in:guild after:2026-11-01 before:2026-11-20`

## 游戏版本

正式服、熊猫人之谜怀旧服、泰坦重铸、燃烧的远征周年服、WoW Forever 和经典怀旧服。目前只在 WoW Forever 上实际游玩测试过，其他版本已对照暴雪界面代码检查。如果在你的版本上发现问题，欢迎反馈。

## 暴雪的限制

- 首领战、大秘境、PvP 比赛中，以及在副本和团本里，游戏不让插件读取聊天，这些消息无法记录，插件会注明漏记了多少条。
- 下线期间的公会聊天无法补回：服务器只以插件读不到的形式提供。
- 记录在退出或 `/reload` 时保存，游戏崩溃会丢失本次会话的记录。

## 许可协议

自由软件，采用 GNU 通用公共许可证第 3 版或更新版本（GPL-3.0-or-later）。
