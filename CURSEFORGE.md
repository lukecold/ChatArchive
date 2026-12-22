# ChatArchive

**Never lose a conversation again.** ChatArchive keeps the chat you choose across sessions and characters,
finds any of it in seconds, and remembers the players worth remembering.

## Chat archive

- **Records what you choose**: guild, officer, party, raid, instance, whispers, Battle.net whispers, say,
  yell, emotes, every numbered or custom channel and your communities. Each type and each channel can be
  switched off.
- **Search from the chat frame**: click the magnifying glass on the chat frame's button bar, or type
  `/cha`. A panel opens above your chat tabs. Filter by text, sender, channel and date range, or click a
  channel's name in a line to see that channel alone. Clear a search and you stay at the line you were
  reading, with everything around it. Scroll bar; Ctrl+wheel turns a page, Shift+wheel jumps to an end. Copy
  opens the results as plain text, ready for Ctrl+C.
- **Works like the chat frame**: click a name to whisper, right-click for the player menu, Shift-click to
  look them up with `/who`, and hover item, quest and achievement links for tooltips.
- **Shared between your characters**: guild and channel chat heard by one character shows up for your
  other characters in the same guild or channel, stored once. Battle.net whispers reach every character.
  Say, party and whispers stay with the character that heard them.
- **Servers kept apart**: each server's history stands alone, with its own message limit, and deleting
  history clears only the server you are on.
- **Command-line search**: `/cha dungeon from:Name in:guild after:2026-11-01 before:2026-11-20`

## Player lists

- **Blacklist**: right-click a name and give a reason. The player gets a black cross next to their name,
  the reason shows on hover, and you are warned when they invite you or are in your group.
- **Good deeds**: note what a helpful player did for you; a green thumbs-up marks them.
- **Notes**: for everything in between; a blue memo marks them.
- **Marks everywhere**: in chat, in the archive, and beside the health bar on nameplates. On a PvP realm,
  right-click an enemy's portrait to note who killed you, or who helped instead, and spot them next time.
- **Recognised after a rename**: players added from chat, a portrait or a nameplate are known by their
  character ID, and the name they had when you added them is shown.
- **Race and class** shown for every listed player. Even players added by typed name get theirs from a
  `/who` lookup.
- **Dated**: every reason, deed and note shows when it was written and by which of your characters, and
  when you last changed it.
- **Easy to edit**: right-click a listed player to edit what you wrote, one note per line, or use [Edit]
  on the Lists page. Right-click the magnifying glass to open a list directly.

## Friends

- **Know your friends at a glance**: a blue pair of figures after the name of a Battle.net friend's
  character, a gold pair for a character on your friends list, in chat and in the archive. A Battle.net
  friend's characters stay marked while they are offline or on another one.
- **Who they are**: right-click the name (Daylight UI's chat, the guild and community lists too) or hover
  it in the archive for the Battle.net account or "Friend", the character they are on now, their level
  and zone, and your note on them.
- **Battle.net whispers that say who**: the character the friend is on and the note you set on them in the
  friends list show beside their name, so you always know who is whispering. The archive shows the
  character they were on when they wrote.

## Sharing

Share lists with friends who run ChatArchive: tick which players and which notes to send. They are asked
before anything is added, and what they receive is marked with who sent it and the day it came. Only the
text travels, so no one can pass a note off as someone else's.

## Game versions

Retail, Mists of Pandaria Classic, Titan Reforged, Burning Crusade Classic Anniversary, WoW Forever and
Classic Era. It has been played on WoW Forever; on the others it is checked against Blizzard's interface
code. Please report anything that looks wrong on your client.

## What Blizzard does not allow

- During boss encounters, Mythic+ and PvP matches, and in dungeons and raids, the game hides chat from
  addons. Those messages can't be recorded; ChatArchive notes how many were missed, counting only the
  channels you picked.
- Guild chat from while you were offline can't be fetched: the server hands it to addons only in a form
  they cannot read.
- History is saved on logout or `/reload`. A game crash loses the current session.

## Languages

English and Simplified Chinese. Every piece of text is in `Locale.lua`, grouped by where it appears;
translations are welcome.

## Source and licence

Source code, issues and translations: [github.com/lukecold/ChatArchive](https://github.com/lukecold/ChatArchive).
Free software under the GNU General Public License v3.0 or later.

---

# 聊天档案

**再也不会找不到聊过的话。** 聊天档案跨会话、跨角色保存你选择的聊天，几秒钟就能找到，还能记住值得记住的玩家。

## 聊天记录

- **按需记录**：公会、官员、小队、团队、副本、密语、战网密语、说、大喊、表情、所有编号频道和自定义频道，以及你加入的社区，每一类、每个频道都可以单独关闭。
- **在聊天框上直接搜索**：点聊天框按钮栏上的放大镜，或输入 `/cha`，聊天标签上方会弹出面板，可按关键词、发言人、频道和日期筛选，点消息前的频道名可只看这个频道。取消搜索后停在刚才看的那条，前后消息都在；有滚动条，Ctrl+滚轮翻页，Shift+滚轮直达最早或最新。「复制」把搜索结果变成纯文本，按 Ctrl+C 即可复制。
- **和聊天框一样好用**：左键名字密语，右键打开玩家菜单，Shift 点名字用 `/who` 查询，物品、任务、成就链接可以悬停查看。
- **多角色共享**：一个角色在公会或频道里记下的聊天，同公会、同频道的其他角色也能看到，只存一份；战网密语全账号可见。说、小队、密语只属于当时在场的角色。
- **多个服务器互不影响**：每个服务器的记录各自独立，条数上限分别计算；删除记录只删当前服务器。
- **命令搜索**：`/cha 副本 from:名字 in:guild after:2026-11-01 before:2026-11-20`

## 玩家名单

- **黑名单**：右键名字并写下原因。对方名字旁会出现黑叉，悬停可看原因；对方邀请你或在你队伍里时会弹出警告。
- **好人记录**：记下谁帮过你，名字旁显示绿色大拇指。
- **记事**：不够拉黑、也算不上好事的事情，也可以记下来，名字旁显示蓝色便签。
- **处处可见**：聊天框、档案窗口和血条旁都会显示标记。在 PvP 服务器上，右键敌对玩家的头像，就能记下谁杀了你、谁没动手反而帮了你，下次遇到一眼认出。
- **改名也认得**：从聊天、头像或血条添加的玩家按角色 ID 识别，改名后照样认得，还会显示添加时的旧名字。
- **种族职业**：名单上的每个玩家都显示种族和职业，手打名字添加的也会通过 `/who` 查到。
- **日期清楚**：每条原因、好事和记事都标明哪天、由你的哪个角色记下，以及你最后一次修改的日期。
- **方便编辑**：右键已记录的玩家即可编辑，一行一条；名单页每行也有[编辑]。右键放大镜可直接打开某个名单。

## 好友

- **一眼认出好友**：战网好友的角色名字后显示蓝色双人图标，游戏好友名单上的角色显示金色双人图标，聊天框和档案里都有；战网好友下线或换号后，他的角色照样认得。
- **对方是谁**：右键名字（Daylight UI 的聊天框、公会和社区成员列表也可以），或在档案里悬停名字，可看到战网账号或「游戏好友」、正在玩的角色、等级、区域和你写的备注。
- **战网密语一看就知道是谁**：对方正在玩的角色和你在好友列表里给他设置的备注都显示在名字旁，再也不会分不清是谁在密你。档案里显示的是对方发消息时玩的角色。

## 分享

可以把名单发给同样装了聊天档案的朋友，勾选分享哪些人、哪几条记录。对方确认后才会合并，收到的记录会标明是谁分享的、哪天收到的。分享时只传文字，没人能冒充别人写的记录。

## 游戏版本

正式服、熊猫人之谜怀旧服、泰坦重铸、燃烧的远征周年服、WoW Forever 和经典怀旧服。目前只在 WoW Forever 上实际测试过，其他版本已对照暴雪界面代码检查。如果在你的版本上发现问题，欢迎反馈。

## 暴雪的限制

- 首领战、大秘境、PvP 比赛中，以及在副本和团本里，游戏不让插件读取聊天，这些消息无法记录，插件会注明漏记了多少条，只算你所选频道的。
- 下线期间的公会聊天无法补回：服务器只以插件读不到的形式提供。
- 记录在退出或 `/reload` 时保存，游戏崩溃会丢失本次会话的记录。

## 源码与许可协议

源码、问题反馈和翻译：[github.com/lukecold/ChatArchive](https://github.com/lukecold/ChatArchive)。自由软件，采用 GNU 通用公共许可证第 3 版或更新版本（GPL-3.0-or-later）。
