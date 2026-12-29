local _, ns = ...

-- Every piece of text ChatArchive shows, in one place.
--
-- To translate: copy the enUS table into `translations` under your client's GetLocale() code (deDE,
-- frFR, ruRU, koKR, zhTW, ...), translate the values and keep the keys. Placeholders (%s, %d) must stay
-- in the same order; \n is a line break. Any key a translation leaves out is shown in English, and a
-- client with no translation shows English throughout.
-- The addon's name and description in the AddOns list are in ChatArchive.toc (## Title-xxXX, ## Notes-xxXX).

local enUS = {
    -- General ------------------------------------------------------------------------------------
    TITLE = "ChatArchive",
    MESSAGE = "%s: %s",                         -- addon name, message: how ChatArchive speaks in chat
    DATE_TIME = "%Y-%m-%d %H:%M",               -- os.date formats
    DATE = "%Y-%m-%d",
    DAY = "%m-%d",
    SEPARATOR = ", ",
    UNKNOWN_NAME = "?",
    -- Buttons: the game's own YES, ACCEPT... are in the client's language, which may be one without text here.
    YES = "Yes",
    NO = "No",
    ACCEPT = "Accept",
    CANCEL = "Cancel",

    -- Chat frame button -------------------------------------------------------------------------
    BUTTON_HINT = "Click to search your chat history (/cha)",
    BUTTON_LISTS_HINT = "Right-click for good deeds, notes and the blacklist",

    -- Search window -----------------------------------------------------------------------------
    SEARCH_HINT = "Text",
    SENDER_HINT = "Sender",
    FROM_HINT = "From date",
    TO_HINT = "To date",
    CHANNELS = "Channels",
    CHANNEL_FILTER = "Channel: %s",              -- the channel filter's button: CHANNEL_ALL, a channel, CHANNELS_COUNT
    CHANNEL_ALL = "all",
    CHANNELS_COUNT = "%d picked",
    ALL_CHANNELS = "All channels",
    RESET = "Reset",
    COPY = "Copy",
    COPY_TITLE = "Copy chat lines",
    COPY_HINT = "%d lines, selected: press %s to copy them.",              -- count, the key (Ctrl+C or Cmd+C)
    COPY_HINT_PART = "%d of the %d lines, around the one in view, selected: press %s to copy them.",
    SETTINGS = "Settings",
    LISTS_BUTTON = "Lists",
    BACK = "Back",
    RESULTS = "Matches: %d",
    RESULTS_CAPPED = "Matches: %d, showing the newest %d",
    NO_RESULTS = "No messages match.",
    BAD_DATE = "Dates must look like 2026-11-20",
    LINK_IN_CHAT = "this link opens a Blizzard window, which only the chat frame may do; click it here: ",

    -- Archived lines ----------------------------------------------------------------------------
    TO = "To %s: ",                             -- fallback for whispers you sent
    CHANNEL_LINE = "%s %s: ",                   -- channel tag ("[Trade]", a link), sender
    SPEAKER_LINE = "%s: ",                      -- sender, when the client has no format of its own
    UNKNOWN_BN = "Battle.net friend",
    GAP = "Not recorded: %d (chat is restricted here: an encounter, instance or PvP match).",

    -- Channel types (settings and the channel filter) --------------------------------------------
    CAT_GUILD = "Guild",
    CAT_OFFICER = "Officer",
    CAT_PARTY = "Party",
    CAT_RAID = "Raid",
    CAT_INSTANCE = "Instance",
    CAT_WHISPER = "Whisper",
    CAT_BN_WHISPER = "Battle.net whisper",
    CAT_SAY = "Say",
    CAT_YELL = "Yell",
    CAT_EMOTE = "Emote",
    CAT_CHANNEL = "Channels",

    -- Settings page -----------------------------------------------------------------------------
    RECORD = "Record these channels",
    RECORD_CUSTOM = "Numbered and custom channels (untick one below to skip it)",
    KEEP_ROWS = "Keep at most this many messages per server",
    KEEP_DAYS = "Delete messages older than this many days (0 = never)",
    STORED = "Messages stored on this server: %d (all servers: %d)",
    SAVE_NOTE = "History is written to disk on logout or /reload; a crash loses this session's messages.",
    CLEAR = "Delete this server's history",
    CLEAR_CONFIRM = "Delete every message ChatArchive has recorded on this server, for all your characters here? Other servers keep theirs, and Battle.net whispers, which belong to the account, stay.",
    FORGET_HINT = "Right-click for more, such as deleting this character.",
    FORGET_ACTION = "Delete this character",
    FORGET_CONFIRM = "Delete %s from ChatArchive? What only that character could see is deleted for good; guild, channel and Battle.net lines your other characters can also see stay. Logging in with it again adds it back.",

    -- Lists page: blacklist and good deeds ---------------------------------------------------------
    TAB_BLACK = "Blacklist",
    TAB_GOOD = "Good deeds",
    TAB_NOTE = "Notes",
    BLACKLIST_NAME_HINT = "Player name",
    BLACKLIST_REASON_HINT = "Reason (optional)",
    GOOD_TEXT_HINT = "What they did",
    NOTE_TEXT_HINT = "What to remember",
    BLACKLIST_ADD_BUTTON = "Add",
    GOOD_ADD_BUTTON = "Note",
    BLACKLIST_NEED_NAME = "Type a player name first.",
    BLACKLIST_COUNT = "Players on the blacklist: %d",
    GOOD_COUNT = "Players with good deeds: %d",
    NOTE_COUNT = "Players with notes: %d",
    UNBLACKLIST_SHORT = "Remove",
    EDIT_SHORT = "Edit",
    LIST_ENTRY = "%s %s: %s",                   -- remove link, player, notes
    LIST_META = "(%s)",                         -- date and who added it, last change; "by name"
    NOTES_SEPARATOR = "; ",
    LIST_NOTE_BY = "%s: ",                      -- LIST_WHO or LIST_SHARED
    LIST_WHO = "%s %s",                         -- day, character that wrote the note
    LIST_SHARED = "%s from %s",                 -- day it came, the player who shared it
    LIST_EDIT_SUFFIX = ", edited %s",           -- after LIST_WHO: day the writer changed the note
    LIST_EDIT_BY_SUFFIX = ", edited %s by %s",  -- day, the character or player who changed it
    BLACKLIST_NO_GUID = "by name",

    -- Right-click menu and dialogs --------------------------------------------------------------
    BLACKLIST_ADD = "Add to blacklist",
    BLACKLIST_EDIT = "Edit blacklist reasons",
    GOOD_EDIT = "Edit good deeds",
    NOTE_EDIT = "Edit notes",
    UNBLACKLIST = "Remove from blacklist",
    GOOD_ADD = "Note a good deed",
    UNGOOD = "Remove from good deeds",
    NOTE_ADD = "Note something",
    UNNOTE = "Remove from notes",
    BLACKLIST_TITLE = "Add %s to the blacklist",   -- dialog titles: player name
    GOOD_TITLE = "A good deed by %s",
    NOTE_TITLE = "A note about %s",
    BLACKLIST_EDIT_TITLE = "Why %s is blacklisted",
    GOOD_EDIT_TITLE = "Good deeds by %s",
    NOTE_EDIT_TITLE = "Notes about %s",
    EDIT_HINT = " (one per line; Ctrl+Enter saves)",

    -- Marks and tooltips on names ---------------------------------------------------------------
    RACE_CLASS = "%s %s",                       -- race, class ("Human Warrior")
    NAME_RACE_CLASS = "%s %s",                  -- name, RACE_CLASS: a tooltip's first line
    FORMER_MARK = " (was %s)",
    BLACKLIST_TOOLTIP = "Blacklisted",
    GOOD_TOOLTIP = "Good deeds",
    NOTE_TOOLTIP = "Notes",
    BLACKLIST_FORMER = "Name when blacklisted: %s",
    LIST_FORMER = "Name when added: %s",
    BLACKLIST_SINCE = "Added %s by %s",         -- date, character

    -- Friends: hovering a friend's name in chat or the archive -----------------------------------
    FRIEND_BNET = "Battle.net friend: %s",      -- the Battle.net name
    FRIEND_WOW = "Friend",
    FRIEND_PLAYING = "Playing %s",              -- character name
    FRIEND_LEVEL = "Level %d",
    FRIEND_LEVEL_AREA = "Level %d, %s",         -- level, zone
    FRIEND_NOTE = "Note: %s",
    BNET_NOTE = "%s (%s)",                      -- a Battle.net name; the character they are on, the note on them
    ENTRY_SHARED = "Shared %s by %s",           -- date it came, the player who shared it
    ENTRY_CHANGED_SUFFIX = ", last changed %s", -- after BLACKLIST_SINCE: date of the latest change
    NOTE_WHO = "%s, by %s",                     -- date, character that wrote the note
    NOTE_SHARED = "%s, shared by %s",           -- date it came, the player who shared it
    NOTE_EDIT_SUFFIX = ", edited %s",           -- after NOTE_WHO: date the writer changed the note
    NOTE_EDIT_BY_SUFFIX = ", edited %s by %s",  -- date, the character or player who changed it
    NO_REASON = "No reason given",
    NO_NOTE = "Nothing written",

    -- Chat messages -----------------------------------------------------------------------------
    BLACKLIST_ADDED = "%s is now on the blacklist.",
    BLACKLIST_REMOVED = "%s is off the blacklist.",
    GOOD_ADDED = "noted a good deed by %s.",
    GOOD_REMOVED = "%s is off the good deeds list.",
    BLACKLIST_EDITED = "updated why %s is blacklisted.",
    GOOD_EDITED = "updated the good deeds by %s.",
    NOTE_EDITED = "updated the notes about %s.",
    NOTE_ADDED = "noted something about %s.",
    NOTE_REMOVED = "%s is off the notes list.",
    BLACKLIST_BY_NAME = "Blacklisted by name: only this name is recognised. After a rename the player is missed, and whoever holds the name later may be marked instead.",
    GOOD_BY_NAME = "Noted by name: only this name is recognised. After a rename the player is missed, and whoever holds the name later may be credited instead.",
    NOTE_BY_NAME = "Noted by name: only this name is recognised. After a rename the player is missed, and the note may end up on whoever holds the name later.",

    -- Group warnings ----------------------------------------------------------------------------
    BLACK_INVITE = "Blacklisted player %s invited you: %s",    -- player, reason
    BLACK_IN_GROUP = "Blacklisted player %s is in your group: %s",
    RENAMED_NAME = "%s (blacklisted as %s)",

    -- Sharing lists --------------------------------------------------------------------------------
    SHARE_BUTTON = "Share",
    SHARE_WITH = "Share lists with this player",
    SHARE_TITLE = "Share lists",
    SHARE_TO = "Send to",
    SHARE_NOTE = "Tick the players and notes to send. The other player needs ChatArchive and must accept.",
    SHARE_SECTION = "%s (%d)",                  -- list name, players
    SHARE_PERSON = "%s (%d)",                   -- player, notes
    SHARE_SEND = "Send",
    SHARE_NEED_TARGET = "Type the name of the player to send to.",
    SHARE_NOTHING = "Tick at least one player or note.",
    SHARE_TOO_BIG = "That is too much to send at once; send fewer players.",
    SHARE_TOO_MANY_PLAYERS = "At most %d players can be sent at once.",
    SHARE_TOO_MANY_NOTES = "%s has more than %d notes; untick some.",
    SHARE_SENT = "sent your lists to %s; waiting for them to accept.",
    SHARE_FAILED = "could not send to %s: %s",
    SHARE_FAIL_LOCKDOWN = "chat is restricted here",
    SHARE_FAIL_OFFLINE = "they are not online",
    SHARE_FAIL_GENERIC = "the game refused the message",
    SHARE_NO_ANSWER = "%s did not answer: they may not have ChatArchive, or did not accept.",
    SHARE_ACCEPTED = "%s accepted your lists.",
    SHARE_DECLINED = "%s declined your lists.",
    SHARE_BUSY = "%s is still answering your previous share; send again later.",
    SHARE_OFFER_TITLE = "%s wants to share lists with you",
    SHARE_OFFER_LINE = "[%s] %s: %s",            -- list name, player, notes
    SHARE_COUNT = "%s %d (%d notes)",           -- list name, players, notes
    SHARE_ACCEPT = "Accept",
    SHARE_DECLINE = "Decline",
    SHARE_IMPORTED = "added lists shared by %s: %d new players, %d new notes.",
    SHARE_UNREADABLE = "%s sent lists that could not be read.",

    -- Slash command -----------------------------------------------------------------------------
    SLASH_HELP = "/cha black || /cha good || /cha note || /cha share || /cha [words] [from:name] [in:guild||officer||party||raid||instance||whisper||bn||say||yell||emote||<channel>] [after:2026-11-01] [before:2026-11-20]",
}

local translations = {}

translations.zhCN = {
    -- General
    TITLE = "聊天档案",
    MESSAGE = "%s：%s",
    SEPARATOR = "，",
    YES = "是",
    NO = "否",
    ACCEPT = "接受",
    CANCEL = "取消",

    -- Chat frame button
    BUTTON_HINT = "点击搜索聊天记录（/cha）",
    BUTTON_LISTS_HINT = "右键打开好人、记事和黑名单",

    -- Search window
    SEARCH_HINT = "关键词",
    SENDER_HINT = "发言人",
    FROM_HINT = "起始日期",
    TO_HINT = "截止日期",
    CHANNELS = "频道",
    CHANNEL_FILTER = "频道：%s",
    CHANNEL_ALL = "全部",
    CHANNELS_COUNT = "已选 %d 个",
    ALL_CHANNELS = "全部频道",
    RESET = "重置",
    COPY = "复制",
    COPY_TITLE = "复制聊天记录",
    COPY_HINT = "已选中 %d 条，按 %s 复制。",
    COPY_HINT_PART = "已选中当前位置前后的 %d 条（共 %d 条），按 %s 复制。",
    SETTINGS = "设置",
    LISTS_BUTTON = "名单",
    BACK = "返回",
    RESULTS = "共 %d 条",
    RESULTS_CAPPED = "共 %d 条，显示最新 %d 条",
    NO_RESULTS = "没有匹配的消息。",
    BAD_DATE = "日期格式应为 2026-11-20",
    LINK_IN_CHAT = "这个链接会打开暴雪界面，只能在聊天框里点击，请点这里：",

    -- Archived lines
    TO = "发送给 %s：",
    CHANNEL_LINE = "%s %s：",
    SPEAKER_LINE = "%s：",
    UNKNOWN_BN = "战网好友",
    GAP = "有 %d 条消息未能记录：此处聊天受暴雪限制（首领战、副本或 PvP 比赛）。",

    -- Channel types
    CAT_GUILD = "公会",
    CAT_OFFICER = "官员",
    CAT_PARTY = "小队",
    CAT_RAID = "团队",
    CAT_INSTANCE = "副本",
    CAT_WHISPER = "密语",
    CAT_BN_WHISPER = "战网密语",
    CAT_SAY = "说",
    CAT_YELL = "大喊",
    CAT_EMOTE = "表情",
    CAT_CHANNEL = "频道",

    -- Settings page
    RECORD = "记录这些频道",
    RECORD_CUSTOM = "编号频道和自定义频道（在下面取消勾选可跳过某个频道）",
    KEEP_ROWS = "每个服务器最多保留的消息条数",
    KEEP_DAYS = "删除多少天以前的消息（0 = 永不删除）",
    STORED = "本服务器已保存 %d 条消息（所有服务器共 %d 条）",
    SAVE_NOTE = "记录在退出或 /reload 时写入磁盘；游戏崩溃会丢失本次会话的消息。",
    CLEAR = "删除本服务器的记录",
    CLEAR_CONFIRM = "删除聊天档案在本服务器记录的所有消息（本服务器的所有角色）？其他服务器的记录不受影响；战网密语属于整个账号，不会删除。",
    FORGET_HINT = "右键可打开菜单，例如删除这个角色。",
    FORGET_ACTION = "删除这个角色",
    FORGET_CONFIRM = "从聊天档案删除 %s？只有这个角色看得到的消息会永久删除；你其他角色也看得到的公会、频道和战网消息会保留。以后再登录这个角色，会重新加入列表。",

    -- Lists page
    TAB_BLACK = "黑名单",
    TAB_GOOD = "好人",
    TAB_NOTE = "记事",
    BLACKLIST_NAME_HINT = "玩家名字",
    BLACKLIST_REASON_HINT = "原因（可留空）",
    GOOD_TEXT_HINT = "做了什么好事",
    NOTE_TEXT_HINT = "记下什么事",
    BLACKLIST_ADD_BUTTON = "加入",
    GOOD_ADD_BUTTON = "记下",
    BLACKLIST_NEED_NAME = "请先输入玩家名字。",
    BLACKLIST_COUNT = "黑名单共 %d 人",
    GOOD_COUNT = "好人记录共 %d 人",
    NOTE_COUNT = "记事共 %d 人",
    UNBLACKLIST_SHORT = "移出",
    EDIT_SHORT = "编辑",
    LIST_ENTRY = "%s %s：%s",
    LIST_META = "（%s）",
    NOTES_SEPARATOR = "；",
    LIST_NOTE_BY = "%s：",
    LIST_WHO = "%s %s",
    LIST_SHARED = "%s %s 分享",
    LIST_EDIT_SUFFIX = "，%s 改",
    LIST_EDIT_BY_SUFFIX = "，%s %s 改",
    BLACKLIST_NO_GUID = "按名字识别",

    -- Right-click menu and dialogs
    BLACKLIST_ADD = "加入黑名单",
    BLACKLIST_EDIT = "编辑黑名单原因",
    GOOD_EDIT = "编辑好事",
    NOTE_EDIT = "编辑记事",
    UNBLACKLIST = "移出黑名单",
    GOOD_ADD = "记一件好事",
    UNGOOD = "移出好人记录",
    NOTE_ADD = "记一件事",
    UNNOTE = "移出记事",
    BLACKLIST_TITLE = "把 %s 加入黑名单",
    GOOD_TITLE = "记下 %s 做的好事",
    NOTE_TITLE = "记下关于 %s 的一件事",
    BLACKLIST_EDIT_TITLE = "编辑 %s 的黑名单原因",
    GOOD_EDIT_TITLE = "编辑 %s 做的好事",
    NOTE_EDIT_TITLE = "编辑关于 %s 的记事",
    EDIT_HINT = "（一行一条，Ctrl+回车保存）",

    -- Marks and tooltips on names
    FORMER_MARK = "（原名 %s）",
    BLACKLIST_TOOLTIP = "黑名单",
    GOOD_TOOLTIP = "好人记录",
    NOTE_TOOLTIP = "记事",
    BLACKLIST_FORMER = "拉黑时的名字：%s",
    LIST_FORMER = "当初记录时的名字：%s",
    BLACKLIST_SINCE = "%s 由 %s 加入",

    -- Friends
    FRIEND_BNET = "战网好友：%s",
    FRIEND_WOW = "游戏好友",
    FRIEND_PLAYING = "正在玩 %s",
    FRIEND_LEVEL = "%d 级",
    FRIEND_LEVEL_AREA = "%d 级，%s",
    FRIEND_NOTE = "备注：%s",
    BNET_NOTE = "%s（%s）",
    ENTRY_SHARED = "%s 由 %s 分享",
    ENTRY_CHANGED_SUFFIX = "，最后修改 %s",
    NOTE_WHO = "%s 由 %s 记录",
    NOTE_SHARED = "%s 由 %s 分享",
    NOTE_EDIT_SUFFIX = "，%s 修改",
    NOTE_EDIT_BY_SUFFIX = "，%s 由 %s 修改",
    NO_REASON = "未填写原因",
    NO_NOTE = "未写内容",

    -- Chat messages
    BLACKLIST_ADDED = "已把 %s 加入黑名单。",
    BLACKLIST_REMOVED = "已把 %s 移出黑名单。",
    GOOD_ADDED = "已记下 %s 做的好事。",
    GOOD_REMOVED = "已把 %s 移出好人记录。",
    BLACKLIST_EDITED = "已更新 %s 的黑名单原因。",
    GOOD_EDITED = "已更新 %s 做的好事。",
    NOTE_EDITED = "已更新关于 %s 的记事。",
    NOTE_ADDED = "已记下关于 %s 的一件事。",
    NOTE_REMOVED = "已把 %s 移出记事。",
    BLACKLIST_BY_NAME = "按名字拉黑只认这个名字：对方改名后会认不出，名字换了主人也可能认错人。",
    GOOD_BY_NAME = "按名字记录只认这个名字：对方改名后会认不出，名字换了主人也可能记到别人头上。",
    NOTE_BY_NAME = "按名字记录只认这个名字：对方改名后会认不出，名字换了主人也可能记到别人头上。",

    -- Group warnings
    BLACK_INVITE = "黑名单玩家 %s 邀请你组队：%s",
    BLACK_IN_GROUP = "黑名单玩家 %s 在你的队伍里：%s",
    RENAMED_NAME = "%s（拉黑时名为 %s）",

    -- Sharing lists
    SHARE_BUTTON = "分享",
    SHARE_WITH = "把名单分享给对方",
    SHARE_TITLE = "分享名单",
    SHARE_TO = "发给",
    SHARE_NOTE = "勾选要发送的人和记录。对方也要装聊天档案，并点击接受。",
    SHARE_SECTION = "%s（%d 人）",
    SHARE_PERSON = "%s（%d 条）",
    SHARE_SEND = "发送",
    SHARE_NEED_TARGET = "请输入要发给的玩家名字。",
    SHARE_NOTHING = "请至少勾选一个人或一条记录。",
    SHARE_TOO_BIG = "一次发送的内容太多，请少选几个人。",
    SHARE_TOO_MANY_PLAYERS = "一次最多发送 %d 人。",
    SHARE_TOO_MANY_NOTES = "%s 的记录超过 %d 条，请少勾几条。",
    SHARE_SENT = "名单已发给 %s，等待对方接受。",
    SHARE_FAILED = "无法发给 %s：%s",
    SHARE_FAIL_LOCKDOWN = "此处聊天受限",
    SHARE_FAIL_OFFLINE = "对方不在线",
    SHARE_FAIL_GENERIC = "游戏拒绝了这条消息",
    SHARE_NO_ANSWER = "%s 没有回应：可能没装聊天档案，或没有点接受。",
    SHARE_ACCEPTED = "%s 接受了你分享的名单。",
    SHARE_DECLINED = "%s 拒绝了你分享的名单。",
    SHARE_BUSY = "%s 还没处理你上一份分享，请稍后再发。",
    SHARE_OFFER_TITLE = "%s 想分享名单给你",
    SHARE_OFFER_LINE = "[%s] %s：%s",
    SHARE_COUNT = "%s %d 人（%d 条）",
    SHARE_ACCEPT = "接受",
    SHARE_DECLINE = "拒绝",
    SHARE_IMPORTED = "已合并 %s 分享的名单：新增 %d 人、%d 条记录。",
    SHARE_UNREADABLE = "%s 发来的名单无法读取。",

    -- Slash command
    SLASH_HELP = "/cha black（黑名单） || /cha good（好人记录） || /cha note（记事） || /cha share（分享名单） || /cha [关键词] [from:名字] [in:guild||officer||party||raid||instance||whisper||bn||say||yell||emote||<频道名>] [after:2026-11-01] [before:2026-11-20]",
}

-- Traditional Chinese clients read the Simplified text until a zhTW translation exists.
translations.zhTW = translations.zhTW or translations.zhCN

ns.L = setmetatable(translations[GetLocale()] or {}, { __index = enUS })
ns.Locales = { enUS = enUS, translations = translations }
