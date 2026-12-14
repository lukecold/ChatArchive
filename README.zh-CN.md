[English](README.md) · **简体中文**

# 聊天档案（ChatArchive）

**下载：**[CurseForge](https://www.curseforge.com/wow/addons/chatarchive)（CurseForge 客户端里也能搜到并安装），或 [GitHub Releases](https://github.com/lukecold/ChatArchive/releases) 里的安装包。

保存你选择的聊天并可随时搜索；提供黑名单、好人和记事，在聊天框和血条上标记。

支持正式服、熊猫人之谜怀旧服、泰坦重铸、燃烧的远征周年服、WoW Forever 和经典怀旧服（目前只在 Forever 上实测过）。不需要任何库或其他插件。

## 功能

**聊天档案**
- 记录你选择的频道：公会、官员、小队、团队、副本、密语、战网密语、说、大喊、表情、自定义频道和社区。
- 聊天框上方的搜索面板：按文字、发言人、频道和日期筛选；点消息前的频道名可只看这个频道。取消搜索后停在刚才看的那条，前后消息都在。
- 有滚动条；滚轮一次 3 行，按住 Ctrl 一次一页，按住 Shift 直接到最早或最新。
- 结果和聊天框一样用：点名字密语，右键打开玩家菜单，Shift 点名字 `/who`。
- 公会和频道聊天在同公会、同频道的角色之间共享。
- 每个服务器的记录和条数上限各自独立。
- 兼容 Daylight UI：停靠在它的聊天框上，窗口换上它的样式。

**玩家名单**
- 黑名单、好人、记事：右键名字、头像或血条，或者直接输入名字。
- 聊天框、档案里的名字旁和血条上显示标记。
- 黑名单上的人邀请你或在你队伍里时会发出警告。
- 对方改名后照样认得；显示种族和职业。
- 每条记录都标明哪天由你的哪个角色写下或修改。

**好友**
- 战网好友和游戏好友在聊天框和档案里的名字后带标记，战网好友下线后他的角色照样认得；右键或悬停名字可看对方是谁、正在玩的角色、等级、区域和你写的备注。
- 战网密语在名字旁显示对方正在玩的角色和你给他写的备注；档案里显示的是对方当时玩的角色。

**分享**
- 把名单发给同样装了聊天档案的朋友，对方确认后才会合并。
- 只传文字，记为由发送方分享。

## 用法

```
/cha                    打开面板（或点聊天框上的放大镜）
/cha 副本 from:萨尔 in:guild after:2026-11-01 before:2026-11-20
/cha black|good|note    打开名单
/cha share              分享名单
```

## 限制

- 首领战、大秘境、PvP 比赛、副本和团本里，游戏不让插件读取聊天；档案会注明漏记了多少条，只算所选频道的。
- 离线期间的公会聊天无法补回。
- 记录在退出或 `/reload` 时保存，游戏崩溃会丢失本次会话。

## 开发

- 测试：`luajit tests/test_chatarchive.lua`
- 发布包：`python3 tools/package.py`
- 对照各客户端界面源码检查接口：`python3 tools/check_api.py <源码检出>`
- 发布：在 `CHANGELOG.md` 的 `## Unreleased` 下写好这一版的说明，然后在 GitHub 运行 **publish** 工作流（Actions → publish → Run workflow），填上版本号。它会改好 TOC 版本号和 changelog 标题、提交并打标签 `v<版本>`，再测试、打包，上传到 CurseForge 和 GitHub Releases。
- 翻译：所有文字都在 `ChatArchive/Locale.lua`。

## 许可协议

GPL-3.0-or-later，见 [LICENSE](LICENSE)。
