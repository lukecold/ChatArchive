-- Run with: luajit tests/test_chatarchive.lua (from the repository root)
package.path = (arg[0]:match("^(.*)/[^/]+$") or ".") .. "/?.lua;" .. package.path
local W = require("fake_wow")
local out = function(s) io.write(s, "\n") end

local passed, failed = 0, 0
-- ONLY=<text> runs just the tests whose name contains it.
local only = os.getenv("ONLY")

local function test(name, fn)
    if only and not name:find(only, 1, true) then return end
    local ok, err = xpcall(fn, debug.traceback)
    if ok then
        passed = passed + 1
    else
        failed = failed + 1
        out("FAIL " .. name .. "\n" .. tostring(err))
    end
end

local function eq(actual, expected, msg)
    if actual ~= expected then
        error((msg or "") .. "\nexpected: " .. tostring(expected) .. "\nactual:   " .. tostring(actual), 2)
    end
end

local function has(haystack, needle, msg)
    if not tostring(haystack):find(needle, 1, true) then
        error((msg or "") .. "\nmissing: " .. needle .. "\nin:      " .. tostring(haystack), 2)
    end
end

local function hasNot(haystack, needle, msg)
    if tostring(haystack):find(needle, 1, true) then
        error((msg or "") .. "\nunexpected: " .. needle .. "\nin:         " .. tostring(haystack), 2)
    end
end

-- Runs a slash-command search, or with no argument opens the window and presses Reset.
local function search(cmd)
    if cmd and cmd ~= "" then
        W.Slash(cmd)
    else
        if not (ChatArchiveFrame and ChatArchiveFrame:IsShown()) then W.Slash("") end
        W.Run(ChatArchiveFrame.Reset, "OnClick")
    end
    return W.Lines()
end

local function fresh()
    W.now = os.time({ year = 2026, month = 11, day = 20, hour = 21, min = 0, sec = 0 })
    W.friends, W.bnetStrangers = {}, nil
    W.player = nil
    W.client = nil
    W.realmLate = nil
    W.realm, W.realmID, W.noPlayerGUID, W.guidLate = nil, nil, nil, nil
    W.daylight, W.daylightBox, W.chatBarHidden, W.communities = nil, nil, nil, {}
    W.regional = nil
    W.unitNameSplit = nil
    W.club = nil
    W.lockdown = nil
    W.prints = {}
    W.levels, W.party, W.lineGUIDs, W.friendList, W.units, W.who = {}, {}, {}, {}, {}, {}
    W.races = {}
    W.faction = nil
    W.addonOut, W.sendResults = {}, {}
    return W.Login(nil)
end

test("records every chosen channel and shows it like the chat frame", function()
    fresh()
    W.Chat("GUILD", "公会集合", "阿尔萨斯", { guid = "Player-WARRIOR-1" })
    W.Chat("OFFICER", "官员会议", "吉安娜")
    W.Chat("PARTY_LEADER", "开怪了", "萨尔")
    W.Chat("RAID_WARNING", "注意躲火", "萨尔")
    W.Chat("INSTANCE_CHAT", "副本里说话", "萨尔")
    W.Chat("SAY", "你好", "路人-别的服")
    W.Chat("YELL", "快跑", "路人")
    W.Chat("WHISPER", "在吗", "吉安娜", { guid = "Player-MAGE-2" })
    W.Chat("WHISPER_INFORM", "在的", "吉安娜")
    W.Chat("CHANNEL", "收矿", "商人", { channelName = "2. 交易 - 暴风城", channelBaseName = "交易 - 暴风城", zoneChannelID = 2 })
    W.Chat("CHANNEL", "自定义频道消息", "某人", { channelName = "5. MyGuildRP", channelBaseName = "MyGuildRP" })

    local lines = search("")
    local all = table.concat(lines, "\n")
    eq(#lines, 11, "one line per message")
    has(lines[1], "[公会]|h |Hplayer:阿尔萨斯:0:0:Player-WARRIOR-1|h[|cffc69b6d阿尔萨斯|r]|h：公会集合")
    has(lines[1], "2026-11-20 21:00")
    has(lines[3], "[队长]|h |Hplayer:萨尔|h")
    has(lines[4], "[团队通知]")
    has(lines[6], "|Hplayer:路人-别的服|h[路人-别的服]|h说：你好")
    has(lines[8], "|Hplayer:吉安娜:0:0:Player-MAGE-2|h[|cff3fc7eb吉安娜|r]|h悄悄地说：在吗")
    has(lines[9], "发送给|Hplayer:吉安娜|h[吉安娜]|h：在的")
    has(lines[10], "|Haddon:ChatArchive:channel:交易|h[交易]|h |Hplayer:商人|h[商人]|h：收矿",
        "zone suffix dropped, the colon as in the client's other lines")
    has(lines[11], "[MyGuildRP]")
    has(all, "官员会议")
end)

test("Forever surname names link and filter exactly as the chat frame sends them", function()
    fresh()
    W.Chat("SAY", "你好", "Bram Redfen", { guid = "Player-MAGE-9" })
    W.Chat("WHISPER_INFORM", "回", "Bram Redfen")
    local lines = search("from:redfen")
    eq(#lines, 2)
    has(lines[1], "|Hplayer:Bram Redfen:0:0:Player-MAGE-9|h[|cff3fc7ebBram Redfen|r]|h说：你好")
    has(lines[2], "发送给|Hplayer:Bram Redfen|h[Bram Redfen]|h：回")
end)

test("the current character is the same recorder whether UnitName joins or splits the surname", function()
    fresh()
    W.Chat("GUILD", "第一次", "萨尔")
    W.unitNameSplit = true
    W.Reload()
    W.Chat("GUILD", "第二次", "萨尔")
    eq(#search(""), 2)
end)

test("on retail the realm keeps same-named characters apart and senders stay Name-Realm", function()
    fresh()
    W.regional = false
    W.Reload()
    W.Chat("GUILD", "本服", "萨尔-影之哀伤")
    W.Chat("SAY", "外服", "萨尔-燃烧之刃")
    local lines = search("")
    has(lines[1], "|Hplayer:萨尔-影之哀伤|h[萨尔]|h")
    has(lines[2], "|Hplayer:萨尔-燃烧之刃|h[萨尔-燃烧之刃]|h")
    W.player = "林风-燃烧之刃"
    W.Reload()
    eq(#search(""), 0, "another realm's character of the same name is another character")
end)

test("a prune while the window is open shows the new line once", function()
    local ns = fresh()
    ns.Store.Settings().maxRows = 10
    search("in:guild")
    for i = 1, 2010 do W.Chat("GUILD", "行 " .. i, "萨尔") end
    W.Chat("GUILD", "最后一行", "萨尔")
    local lines = W.Lines()
    eq(#lines, 10)
    local n = 0
    for _, l in ipairs(lines) do if l:find("最后一行", 1, true) then n = n + 1 end end
    eq(n, 1)
end)

test("player links carry no stale line id", function()
    fresh()
    W.Chat("SAY", "hi", "萨尔", { lineID = 987 })
    local line = search("")[1]
    has(line, "|Hplayer:萨尔|h")
    hasNot(line, "987")
end)

test("clicking a name or item goes through SetItemRef with the default chat frame", function()
    fresh()
    W.Chat("GUILD", "看 |cffa335ee|Hitem:19019::::::::60:::::|h[雷霆之怒]|h|r", "阿尔萨斯")
    search("")
    local results = ChatArchiveFrame.Results
    W.Run(results, "OnHyperlinkClick", "player:阿尔萨斯", "[阿尔萨斯]", "LeftButton")
    W.Run(results, "OnHyperlinkClick", "player:阿尔萨斯", "[阿尔萨斯]", "RightButton")
    W.Run(results, "OnHyperlinkClick", "item:19019::::::::60:::::", "[雷霆之怒]", "LeftButton")
    eq(#W.itemRefCalls, 2)
    eq(W.itemRefCalls[1].frame, DEFAULT_CHAT_FRAME, "the default chat frame owns the edit box SendTell needs")
    eq(W.itemRefCalls[2].button, "RightButton")
    eq(ItemRefTooltip.hyperlink, "item:19019::::::::60:::::", "items open the item tooltip without ShowUIPanel")
    eq(ItemRefTooltip:IsShown(), true)
    W.modified = true
    W.Run(results, "OnHyperlinkClick", "item:19019::::::::60:::::", "[雷霆之怒]", "LeftButton")
    W.modified = nil
    eq(W.itemRefCalls[3].link, "item:19019::::::::60:::::", "shift-click still links it in chat")
end)

test("unticked channels and categories are not recorded", function()
    local ns = fresh()
    ns.Store.Settings().record.SAY = false
    ns.Store.Settings().skipChannels["综合"] = true
    W.Chat("SAY", "不该记录", "路人")
    W.Chat("CHANNEL", "也不该记录", "路人", { channelName = "1. 综合 - 艾尔文森林", channelBaseName = "综合 - 艾尔文森林", zoneChannelID = 1 })
    W.Chat("EMOTE", "跳舞", "路人")
    W.Chat("GUILD", "要记录", "路人")
    local lines = search("")
    eq(#lines, 1)
    has(lines[1], "要记录")
    eq(ns.Store.Settings().knownChannels["综合"], true, "a skipped channel still shows up in settings")
end)

test("restricted chat is never touched and leaves one gap line", function()
    fresh()
    W.Chat("GUILD", "之前", "萨尔")
    W.Fire("CHAT_MSG_PARTY", W.Secret(), W.Secret(), "", "", "", "", 0, 0, "", 0, 5, W.Secret(), 0)
    W.Fire("CHAT_MSG_RAID", W.Secret(), W.Secret(), "", "", "", "", 0, 0, "", 0, 6, W.Secret(), 0)
    W.Fire("CHAT_MSG_WHISPER", W.Secret(), W.Secret(), "", "", "", "", 0, 0, "", 0, 7, W.Secret(), 0)
    W.Chat("GUILD", "之后", "萨尔")
    local lines = search("")
    eq(#lines, 3)
    has(lines[2], "有 3 条消息未能记录")
    has(lines[3], "之后")
end)

test("history survives /reload, secrets never reach the saved file", function()
    fresh()
    W.Chat("WHISPER", "记住我", "吉安娜")
    W.Fire("CHAT_MSG_SAY", W.Secret(), W.Secret(), "", "", "", "", 0, 0, "", 0, 5, W.Secret(), 0)
    W.Reload()
    W.Chat("GUILD", "重载之后", "萨尔")
    local lines = search("")
    eq(#lines, 3)
    has(lines[1], "记住我")
    has(lines[2], "有 1 条消息未能记录")
    has(lines[3], "重载之后")
end)

test("a gap line counts only the lost lines of the channels picked", function()
    fresh()
    W.Chat("GUILD", "之前", "萨尔")
    W.Fire("CHAT_MSG_PARTY", W.Secret(), W.Secret(), "", "", "", "", 0, 0, "", 0, 5, W.Secret(), 0)
    W.Fire("CHAT_MSG_RAID", W.Secret(), W.Secret(), "", "", "", "", 0, 0, "", 0, 6, W.Secret(), 0)
    W.Fire("CHAT_MSG_RAID_LEADER", W.Secret(), W.Secret(), "", "", "", "", 0, 0, "", 0, 7, W.Secret(), 0)
    W.Fire("CHAT_MSG_WHISPER", W.Secret(), W.Secret(), "", "", "", "", 0, 0, "", 0, 8, W.Secret(), 0)
    W.Fire("CHAT_MSG_CHANNEL", W.Secret(), W.Secret(), "", W.Secret(), "", "", W.Secret(), 0, W.Secret(), 0, 9, W.Secret(), 0)
    W.Chat("GUILD", "之后", "萨尔")
    W.Reload()
    has(search("")[2], "有 5 条消息未能记录")
    local lines = search("in:w")
    eq(#lines, 1)
    has(lines[1], "有 1 条消息未能记录")
    has(search("in:raid in:p")[1], "有 3 条消息未能记录")
    has(search("in:交易")[1], "有 1 条消息未能记录", "a lost channel line's channel is unknown: it counts for any")
    has(search("in:channel in:w")[1], "有 2 条消息未能记录")
    lines = search("in:guild")
    eq(#lines, 2, "no lost guild lines: no gap line")
    hasNot(table.concat(lines, ""), "未能记录")
end)

test("a gap line from before categories were kept still shows under every filter", function()
    fresh()
    W.Fire("CHAT_MSG_RAID", W.Secret(), W.Secret(), "", "", "", "", 0, 0, "", 0, 5, W.Secret(), 0)
    W.Fire("CHAT_MSG_RAID", W.Secret(), W.Secret(), "", "", "", "", 0, 0, "", 0, 6, W.Secret(), 0)
    local rows = ChatArchiveDB.rows
    rows[#rows][8] = nil   -- as 1.3.0 wrote it
    W.Reload()
    has(search("in:guild")[1], "有 2 条消息未能记录")
    has(search("")[1], "有 2 条消息未能记录")
end)

test("full-text search ignores markup and case, and needs every word", function()
    fresh()
    W.Chat("GUILD", "谁要 |cffa335ee|Hitem:19019|h[Thunderfury]|h|r 便宜卖", "阿尔萨斯")
    W.Chat("GUILD", "LFG Deadmines tank", "萨尔")
    W.Chat("GUILD", "lfg 哀嚎洞穴", "萨尔")
    eq(#search("thunderfury"), 1)
    eq(#search("item"), 0, "link data is not text")
    eq(#search("LFG"), 2)
    eq(#search("lfg deadmines"), 1)
    eq(#search("哀嚎"), 1)
    eq(#search("便宜 哀嚎"), 0)
end)

test("filters by sender, channel and date range together", function()
    fresh()
    W.now = os.time({ year = 2026, month = 11, day = 1, hour = 10 })
    W.Chat("GUILD", "十一月一日 公会", "阿尔萨斯")
    W.Chat("PARTY", "十一月一日 小队", "阿尔萨斯")
    W.now = os.time({ year = 2026, month = 11, day = 10, hour = 23, min = 59 })
    W.Chat("GUILD", "十一月十日 公会", "阿尔萨斯")
    W.Chat("GUILD", "十一月十日 吉安娜", "吉安娜")
    W.Chat("CHANNEL", "交易消息", "阿尔萨斯", { channelName = "2. 交易 - 暴风城", channelBaseName = "交易 - 暴风城", zoneChannelID = 2 })
    W.now = os.time({ year = 2026, month = 11, day = 20, hour = 9 })
    W.Chat("GUILD", "十一月二十日", "阿尔萨斯")

    eq(#search("from:阿尔"), 5)
    eq(#search("in:guild"), 4)
    eq(#search("in:交易"), 1)
    eq(#search("in:guild in:party from:阿尔萨斯"), 4)
    local lines = search("in:guild from:阿尔萨斯 after:2026-11-02 before:2026-11-10")
    eq(#lines, 1, "the end date includes that whole day")
    has(lines[1], "十一月十日 公会")
    eq(#search("after:2026-11-20"), 1)
end)

test("the end date covers the whole day, also on a daylight-saving change", function()
    fresh()
    -- 2026-11-01 is 25 hours long in zones that leave DST that night (run with TZ=America/New_York).
    W.now = os.time({ year = 2026, month = 11, day = 1, hour = 23, min = 30 })
    W.Chat("GUILD", "最后半小时", "萨尔")
    W.now = os.time({ year = 2026, month = 11, day = 2, hour = 0, min = 10 })
    W.Chat("GUILD", "第二天", "萨尔")
    local lines = search("before:2026-11-01")
    eq(#lines, 1)
    has(lines[1], "最后半小时")
end)

test("an impossible date is refused", function()
    fresh()
    W.Chat("GUILD", "x", "萨尔")
    W.Slash("after:2026-02-31")
    W.FlushTimers()
    has(ChatArchiveFrame.Status:GetText(), "日期格式应为")
end)

test("a prune during a running search restarts it instead of failing", function()
    local ns = fresh()
    ns.Store.Settings().maxRows = 30000
    for i = 1, 32000 do W.Chat("GUILD", "消息 " .. i, "萨尔") end
    W.Slash("消息")
    W.Chat("GUILD", "消息 32001", "萨尔")
    local lines = W.Lines()
    eq(ns.Store.Count(), 30000)
    eq(#lines, 3000)
    has(lines[3000], "消息 32001")
    has(ChatArchiveFrame.Status:GetText(), "共 30000 条")
end)

test("a message that arrives during a running search is shown exactly once", function()
    local ns = fresh()
    for i = 1, 20000 do W.Chat("GUILD", "旧 " .. i, "萨尔") end
    W.Slash("in:guild")
    W.Chat("GUILD", "搜索途中", "萨尔")
    local lines = W.Lines()
    local n = 0
    for _, l in ipairs(lines) do if l:find("搜索途中", 1, true) then n = n + 1 end end
    eq(n, 1)
    has(lines[#lines], "搜索途中")
    eq(ns.Store.Count(), 20001)
end)

test("delete all history during a search leaves an empty, working window", function()
    fresh()
    for i = 1, 20000 do W.Chat("GUILD", "旧 " .. i, "萨尔") end
    W.Slash("in:guild")
    StaticPopupDialogs.CHATARCHIVE_CLEAR.OnAccept()
    eq(#W.Lines(), 0)
    W.Chat("GUILD", "清空之后", "萨尔")
    eq(#ChatArchiveFrame.Results.messages, 1)
end)

test("clicking a channel's name in the archive shows that channel alone; clicking it again, every channel", function()
    fresh()
    W.Chat("CHANNEL", "今晚活动", "路人 甲", { channelName = "6. 夜色镇的首页人们", channelBaseName = "夜色镇的首页人们" })
    W.Chat("CHANNEL", "收矿", "商人", { channelName = "2. 交易 - 暴风城", channelBaseName = "交易 - 暴风城", zoneChannelID = 2 })
    W.Chat("GUILD", "公会集合", "阿尔萨斯")
    local lines = search("")
    eq(#lines, 3)
    eq(ChatArchiveFrame.Channels:GetText(), "频道：全部", "the button says it filters by channel")
    has(lines[1], "|Haddon:ChatArchive:channel:夜色镇的首页人们|h[夜色镇的首页人们]|h")
    local function click() W.Run(ChatArchiveFrame.Results, "OnHyperlinkClick",
        "addon:ChatArchive:channel:夜色镇的首页人们", "[夜色镇的首页人们]", "LeftButton") end
    click()
    lines = W.Lines()
    eq(#lines, 1)
    has(lines[1], "今晚活动")
    eq(ChatArchiveFrame.Channels:GetText(), "频道：夜色镇的首页人们")
    click()
    eq(#W.Lines(), 3)
    eq(ChatArchiveFrame.Channels:GetText(), "频道：全部")
    W.Choose(ChatArchiveFrame.Channels, "公会")
    eq(ChatArchiveFrame.Channels:GetText(), "频道：公会")
    W.Choose(ChatArchiveFrame.Channels, "交易")
    eq(ChatArchiveFrame.Channels:GetText(), "频道：已选 2 个")
    eq(#W.Lines(), 2)
end)

test("a community's chat is kept as a channel under the community's name, and filtered like one", function()
    fresh()
    W.communities = { [123] = "夜色镇的首页人们" }
    local COMMUNITY = { channelName = "7. Community:123:1", channelBaseName = "Community:123:1", lineID = 41, guid = "Player-MAGE-41" }
    W.Chat("COMMUNITIES_CHANNEL", "今晚活动", "路人 甲", COMMUNITY)
    W.Chat("SAY", "说一句", "路人 乙")
    local lines = search("")
    eq(#lines, 2)
    has(lines[1], "|Haddon:ChatArchive:channel:夜色镇的首页人们|h[夜色镇的首页人们]|h |Hplayer:路人 甲")
    has(lines[1], "今晚活动")
    eq(#search("in:夜色镇的首页人们"), 1)
    local listed = false
    for _, item in ipairs(W.Menu(ChatArchiveFrame.Channels)) do listed = listed or item.text == "夜色镇的首页人们" end
    eq(listed, true, "in the channel menu")

    -- Switched off on the settings page like any channel.
    W.Run(ChatArchiveFrame.SettingsButton, "OnClick")
    W.Run(ChatArchiveFrame.Settings, "OnShow")
    for _, check in ipairs(ChatArchiveFrame.Settings.channelChecks) do
        if check.label:GetText() == "夜色镇的首页人们" then
            check:SetChecked(false)
            W.Run(check, "OnClick")
        end
    end
    W.Chat("COMMUNITIES_CHANNEL", "关掉以后", "路人 甲", COMMUNITY)
    eq(#search("关掉以后"), 0)

    -- A Battle.net community speaks with accounts, not characters: not kept.
    W.Chat("COMMUNITIES_CHANNEL", "战网社群", "|Kq9|k", { channelName = "8. Community:456:1", channelBaseName = "Community:456:1",
        bnSenderID = 9 })
    eq(#search("战网社群"), 0)
    -- Before the client knows the community, its channel's own name.
    W.Chat("COMMUNITIES_CHANNEL", "还没加载", "路人 丙", { channelName = "9. Community:789:1", channelBaseName = "Community:789:1" })
    has(search("还没加载")[1], "[Community:789:1]")
end)

test("the results and the lists page scroll with a bar; the wheel moves three lines, a page with Ctrl, to an end with Shift", function()
    fresh()
    for i = 1, 40 do W.Chat("SAY", "第 " .. i .. " 条", "路人 甲") end
    search("")
    local box = ChatArchiveFrame.Results
    eq(box.scrollBar ~= nil, true, "a scroll bar beside the results")
    eq(box.scrollBar.noMouseWheel, true, "the wheel stays the archive's own")
    box.visibleCount = 10
    W.Run(box, "OnMouseWheel", 1)
    eq(box:GetScrollOffset(), 3)
    W.ctrl = true
    W.Run(box, "OnMouseWheel", 1)
    W.ctrl = nil
    eq(box:GetScrollOffset(), 13, "Ctrl: a page")
    W.shift = true
    W.Run(box, "OnMouseWheel", 1)
    eq(box:GetScrollOffset(), box:GetMaxScrollRange(), "Shift: the oldest")
    W.Run(box, "OnMouseWheel", -1)
    W.shift = nil
    eq(box:GetScrollOffset(), 0, "and the newest")
    W.Run(ChatArchiveFrame.BlacklistButton, "OnClick")
    eq(ChatArchiveFrame.Blacklist.List.scrollBar ~= nil, true, "the lists page too")
end)

test("clearing a search keeps the line in view, now amid every line around it", function()
    fresh()
    for i = 1, 40 do W.Chat("SAY", (i % 10 == 0 and "特别的 " or "") .. "第 " .. i .. " 条", "路人 甲") end
    local lines = search("特别")
    eq(#lines, 4)
    local box = ChatArchiveFrame.Results
    box.visibleCount = 1
    box:SetScrollOffset(2)              -- the match "第 20 条" in view
    has(box.messages[#box.messages - 2].text, "第 20 条")
    ChatArchiveFrame.Text:SetText("")
    W.Run(ChatArchiveFrame.Text, "OnEnterPressed")
    lines = W.Lines()
    eq(#lines, 40)
    local shown = box.messages[#box.messages - box:GetScrollOffset()].text
    has(shown, "特别的 第 20 条", "the same line, now with the ones before and after it")
    -- A new search goes to the newest matches as before.
    ChatArchiveFrame.Text:SetText("特别")
    W.Run(ChatArchiveFrame.Text, "OnEnterPressed")
    W.Lines()
    eq(box:GetScrollOffset(), 0)
end)

test("emotes show the name without brackets, like the chat frame", function()
    local ns = fresh()
    ns.Store.Settings().record.EMOTE = true
    W.Chat("EMOTE", "向你挥手。", "萨尔")
    has(search("")[1], "|Hplayer:萨尔|h萨尔|h 向你挥手。")
end)

test("a bad date is reported instead of searching", function()
    fresh()
    W.Chat("GUILD", "x", "萨尔")
    W.Slash("after:11/20/2026")
    W.FlushTimers()
    has(ChatArchiveFrame.Status:GetText(), "日期格式应为")
end)

test("the window shows the logged-in character's chat; the dropdown switches to another, never both", function()
    fresh()
    W.Chat("WHISPER_INFORM", "大号密你", "吉安娜 普罗德摩尔")
    W.player = "白鹭 晚晴"
    W.Reload()
    W.Chat("GUILD", "小号说的", "萨尔")
    local lines = search("")
    eq(#lines, 1)
    has(lines[1], "小号说的")

    local menu = W.Menu(ChatArchiveFrame.Characters)
    eq(#menu, 2, "only characters, no all-characters entry")
    eq(menu[1].text, "林风 远行")
    eq(menu[2].text, "白鹭 晚晴")
    eq(menu[2].selected, true, "the logged-in character is picked")

    W.Choose(ChatArchiveFrame.Characters, "林风 远行")
    lines = W.Lines()
    eq(#lines, 1)
    has(lines[1], "发送给|Hplayer:吉安娜 普罗德摩尔|h")
    hasNot(lines[1], "<", "no character tag")
    W.Run(ChatArchiveFrame.Results, "OnHyperlinkClick", "player:吉安娜 普罗德摩尔", "[吉安娜 普罗德摩尔]", "LeftButton")
    eq(W.itemRefCalls[#W.itemRefCalls].link, "player:吉安娜 普罗德摩尔", "whispers from the character now logged in")

    W.Run(ChatArchiveFrame.Reset, "OnClick")
    lines = W.Lines()
    eq(#lines, 1)
    has(lines[1], "小号说的", "reset goes back to the logged-in character")
end)

test("Battle.net whispers keep the BattleTag and link to today's account id", function()
    fresh()
    W.friends = { { battleTag = "Friend#1234", accountName = "|Kq7|k", sessionID = 7 } }
    W.Chat("BN_WHISPER", "战网你好", "|Kq7|k", { bnSenderID = 7 })
    W.Chat("BN_WHISPER_INFORM", "回你", "|Kq7|k", { bnSenderID = 7 })
    local saved = ChatArchiveDB
    W.Reload()
    W.friends = { { battleTag = "Friend#1234", accountName = "|Kq3|k", sessionID = 3 } }
    local lines = search("from:friend")
    eq(#lines, 2)
    has(lines[1], "|HBNplayer:|Kq3|k:3:0:BN_WHISPER:0|h[Friend]|h悄悄地说：战网你好")
    has(lines[2], "发送给|HBNplayer:|Kq3|k:3")
    W.friends = {}
    W.Reload()
    has(search("")[1], "[Friend]悄悄地说：", "no longer a friend: plain name")
    hasNot(table.concat(search(""), ""), "|Kq7|k", "session tokens are never stored")
    local _ = saved
end)

test("retention drops the oldest rows by count and by age", function()
    local ns = fresh()
    ns.Store.Settings().maxRows = 3
    for i = 1, 3 + 2000 + 1 do W.Chat("GUILD", "消息" .. i, "萨尔") end
    local lines = search("")
    eq(#lines, 3)
    has(lines[3], "消息2004")

    ns = fresh()
    ns.Store.Settings().maxDays = 30
    W.now = os.time({ year = 2026, month = 9, day = 1 })
    W.Chat("GUILD", "很久以前", "萨尔")
    W.now = os.time({ year = 2026, month = 11, day = 19 })
    W.Chat("GUILD", "最近", "萨尔")
    W.now = os.time({ year = 2026, month = 11, day = 20 })
    W.Reload()
    lines = search("")
    eq(#lines, 1)
    has(lines[1], "最近")
end)

test("a large archive is searched in chunks and shows the newest results", function()
    local ns = fresh()
    for i = 1, 40000 do W.Chat("GUILD", (i % 2 == 0) and ("偶数 " .. i) or ("奇数 " .. i), "萨尔") end
    W.Slash("偶数")
    local before = #ChatArchiveFrame.Results.messages
    eq(before, 0, "results arrive after the remaining chunks run")
    local lines = W.Lines()
    eq(#lines, 3000)
    has(lines[3000], "偶数 40000")
    has(ChatArchiveFrame.Status:GetText(), "共 20000 条，显示最新 3000 条")
    eq(ns.Store.Count(), 40000)
end)

test("new messages appear live when they match the open search", function()
    fresh()
    W.Chat("GUILD", "旧的", "萨尔")
    search("in:guild")
    W.Chat("GUILD", "新的", "萨尔")
    W.Chat("SAY", "不匹配", "萨尔")
    local lines = {}
    for _, m in ipairs(ChatArchiveFrame.Results.messages) do lines[#lines + 1] = m.text end
    eq(#lines, 2)
    has(lines[2], "新的")
end)

test("delete all history empties the archive", function()
    fresh()
    W.Chat("GUILD", "x", "萨尔")
    StaticPopupDialogs.CHATARCHIVE_CLEAR.OnAccept()
    eq(#search(""), 0)
    has(ChatArchiveFrame.Status:GetText(), "没有匹配的消息")
end)

test("the chat frame's button bar opens the archive docked above the chat frame", function()
    fresh()
    W.Chat("GUILD", "按钮打开", "萨尔")
    local button = ChatArchiveChatButton
    eq(button.parent, ChatFrame1ButtonFrame, "lives on the chat frame's button bar")
    eq(button.points[1].rel, ChatFrameMenuButton, "sits above the chat menu button")
    W.Run(button, "OnClick")
    eq(ChatArchiveFrame:IsShown(), true)
    local anchor = ChatArchiveFrame.points[#ChatArchiveFrame.points]
    eq(anchor.point, "BOTTOMLEFT")
    eq(anchor.rel, DEFAULT_CHAT_FRAME)
    eq(anchor.relPoint, "TOPLEFT")
    eq(ChatArchiveFrame.width, 500, "never narrower than the filter rows need")
    has(W.Lines()[1], "按钮打开")
    W.Run(button, "OnClick")
    eq(ChatArchiveFrame:IsShown(), false)

    DEFAULT_CHAT_FRAME.width = 700
    W.Run(button, "OnClick")
    eq(ChatArchiveFrame.width, 712, "as wide as a wide chat frame")
end)

test("with Daylight UI's chat, the button sits on its panel's top left corner and the archive opens above it", function()
    fresh()
    W.daylight = true
    W.Login(nil)
    W.FlushTimers()
    local button = ChatArchiveChatButton
    local panel = DaylightUI.API.GetFrame("chat")
    eq(button.parent, panel, "shown and faded with Daylight UI's panel, not the game's hidden chat frame")
    local point = button.points[#button.points]
    eq(point.rel, panel)
    eq(point.point .. ">" .. point.relPoint, "BOTTOMLEFT>TOPLEFT", "outside its tab row and its icons")
    eq(button:IsShown(), true)
    W.Run(button, "OnClick")
    local anchor = ChatArchiveFrame.points[#ChatArchiveFrame.points]
    eq(anchor.rel, panel, "docked above Daylight UI's chat")
    eq(anchor.point .. ">" .. anchor.relPoint, "BOTTOMLEFT>TOPLEFT")
    if anchor.y <= point.y + button.height then error("the archive must clear the button, to close it again") end
    eq(ChatArchiveFrame.width, 640, "as wide as its panel")
end)

test("when another UI hides the chat frame's button bar, the button moves to the chat frame's corner", function()
    fresh()
    W.chatBarHidden = true
    W.Login(nil)
    W.FlushTimers()
    local button = ChatArchiveChatButton
    eq(button.parent, DEFAULT_CHAT_FRAME)
    eq(button.points[#button.points].point, "TOPRIGHT")
    W.chatBarHidden = nil
end)

test("settings replace the filters and results until Back is pressed", function()
    fresh()
    search("")
    W.Run(ChatArchiveFrame.SettingsButton, "OnClick")
    eq(ChatArchiveFrame.Settings:IsShown(), true)
    eq(ChatArchiveFrame.Results:IsShown(), false)
    eq(ChatArchiveFrame.Text:IsShown(), false)
    W.Run(ChatArchiveFrame.SettingsButton, "OnClick")
    eq(ChatArchiveFrame.Results:IsShown(), true)
    eq(ChatArchiveFrame.Text:IsShown(), true)
end)

-- Levels and blacklist -----------------------------------------------------------------------------

-- The entry with this text in a right-click menu.
local function menuItem(items, text)
    for _, item in ipairs(items) do
        if item.text == text then return item end
    end
    error("no menu entry " .. text)
end

-- Types into the open list dialog and presses its accept button.
local function fillDialog(text, title)
    local dialog = ChatArchiveNoteDialog
    eq(dialog:IsShown(), true)
    if title then eq(dialog.title, title) end
    dialog.Edit:SetText(text or "")
    W.Run(dialog.Accept, "OnClick")
    eq(dialog:IsShown(), false)
end

local ADD_ITEM = { black = "加入黑名单", good = "记一件好事", note = "记一件事" }
local EDIT_ITEM = { black = "编辑黑名单原因", good = "编辑好事", note = "编辑记事" }

-- Records one more note on a list through the right-click menu: a new entry, or an edit of the existing
-- one with the note as a new top line.
local function record(kind, name, text, lineID, title)
    local items = W.UnitMenu("MENU_UNIT_FRIEND", { name = name, lineID = lineID })
    for _, item in ipairs(items) do
        if item.text == EDIT_ITEM[kind] then
            item.choose()
            local old = ChatArchiveNoteDialog.Edit:GetText()
            return fillDialog(text .. (old ~= "" and ("\n" .. old) or ""))
        end
    end
    menuItem(items, ADD_ITEM[kind]).choose()
    fillDialog(text, title)
end

local function blacklist(name, reason, lineID)
    local items = W.UnitMenu("MENU_UNIT_FRIEND", { name = name, lineID = lineID })
    menuItem(items, "加入黑名单").choose()
    fillDialog(reason, "把 " .. name .. " 加入黑名单")
end

test("restricted chat names are left alone", function()
    fresh()
    eq(W.ChatName("CHAT_MSG_SAY", "萨尔", W.Secret(), W.Secret()), "萨尔")
end)

test("right-click a chat name to blacklist with a reason; the name is marked and the reason shows on hover", function()
    fresh()
    W.lineGUIDs[77] = "Player-WARRIOR-9"
    blacklist("骗子 张三", "拍卖行骗金", 77)
    has(W.prints[#W.prints], "已把 骗子 张三 加入黑名单")
    eq(W.ChatName("CHAT_MSG_CHANNEL", "骗子", "骗子 张三", "Player-WARRIOR-9"), "骗子 |TInterface\\AddOns\\ChatArchive\\Media\\Black:0|t")
    eq(W.ChatName("CHAT_MSG_SAY", "改名了", "改名 李四", "Player-WARRIOR-9"), "改名了 |TInterface\\AddOns\\ChatArchive\\Media\\Black:0|t|cffff2020（原名 骗子 张三）|r", "same GUID under another name")

    GameTooltip.lines = { "别人的提示" }
    W.Run(ChatFrame1, "OnHyperlinkEnter", "player:路人 甲:78:SAY")
    eq(GameTooltip.lines[1], "别人的提示", "a player not on the list leaves the tooltip alone")
    W.Run(ChatFrame1, "OnHyperlinkEnter", "player:骗子 张三:77:CHANNEL:2")
    eq(GameTooltip.lines[2], "黑名单")
    eq(GameTooltip.lines[3], "拍卖行骗金")
    eq(GameTooltip.lines[4], "2026-11-20 由 林风 远行 记录")

    local items = W.UnitMenu("MENU_UNIT_FRIEND", { name = "骗子 张三", lineID = 77 })
    menuItem(items, "移出黑名单").choose()
    eq(W.ChatName("CHAT_MSG_SAY", "骗子", "骗子 张三", "Player-WARRIOR-9"), "骗子", "unmarked once removed")
end)

test("unit menus join first name and surname; your own menu has no entry", function()
    fresh()
    W.party.party1 = { name = "牧中无忍", surname = "虚空", guid = "Player-PRIEST-5" }
    local items = W.UnitMenu("MENU_UNIT_PARTY", { unit = "party1", name = "牧中无忍", surname = "虚空" })
    menuItem(items, "加入黑名单").choose()
    fillDialog("", "把 牧中无忍 虚空 加入黑名单")
    eq(W.ChatName("CHAT_MSG_SAY", "改名", "改名 后", "Player-PRIEST-5"):find("原名 牧中无忍 虚空", 1, true) ~= nil, true,
        "the unit's GUID was kept")
    eq(#W.UnitMenu("MENU_UNIT_FRIEND", { name = "林风 远行" }), 0)
end)

test("a blacklisted player inviting you or in your group raises a warning, once per stay", function()
    fresh()
    W.lineGUIDs[5] = "Player-ROGUE-3"
    blacklist("毛人 王五", "", 5)
    W.Fire("PARTY_INVITE_REQUEST", "毛人", false, false, false, true, false, false, "Player-ROGUE-3", false)
    eq(W.Warnings()[1], "黑名单玩家 毛人 王五 邀请你组队：未填写原因")

    W.party.party1 = { name = "毛人", surname = "王五", guid = "Player-ROGUE-3" }
    W.Fire("GROUP_ROSTER_UPDATE")
    W.Fire("GROUP_ROSTER_UPDATE")
    eq(#W.Warnings(), 2)
    eq(W.Warnings()[2], "黑名单玩家 毛人 王五 在你的队伍里：未填写原因")
    W.party.party1 = nil
    W.Fire("GROUP_ROSTER_UPDATE")
    W.party.party1 = { name = "毛人", surname = "王五", guid = "Player-ROGUE-3" }
    W.Fire("GROUP_ROSTER_UPDATE")
    eq(#W.Warnings(), 3, "rejoining warns again")
end)

test("after a rename the blacklisted name is shown in chat, on hover, in warnings and in the archive", function()
    fresh()
    W.lineGUIDs[7] = "Player-ROGUE-3"
    blacklist("骗子 张三", "拍卖行骗金", 7)

    W.lineGUIDs[8] = "Player-ROGUE-3"
    W.Chat("SAY", "我是新人", "老实 王五", { guid = "Player-ROGUE-3" })
    eq(W.ChatName("CHAT_MSG_SAY", "老实", "老实 王五", "Player-ROGUE-3"), "老实 |TInterface\\AddOns\\ChatArchive\\Media\\Black:0|t|cffff2020（原名 骗子 张三）|r")

    W.Run(ChatFrame1, "OnHyperlinkEnter", "player:老实 王五:8:SAY")
    eq(GameTooltip.lines[1], "老实 王五 潜行者", "the race and class the client knows; no colour known for it here")
    eq(GameTooltip.lines[3], "拉黑时的名字：骗子 张三")
    eq(GameTooltip.lines[4], "拍卖行骗金")

    W.Fire("PARTY_INVITE_REQUEST", "老实", false, false, false, true, false, false, "Player-ROGUE-3", false)
    eq(W.Warnings()[1], "黑名单玩家 老实 王五（拉黑时名为 骗子 张三） 邀请你组队：拍卖行骗金")
    W.party.party1 = { name = "老实", surname = "王五", guid = "Player-ROGUE-3" }
    W.Fire("GROUP_ROSTER_UPDATE")
    eq(W.Warnings()[2], "黑名单玩家 老实 王五（拉黑时名为 骗子 张三） 在你的队伍里：拍卖行骗金")

    has(search("")[1], "[老实 王五 |TInterface\\AddOns\\ChatArchive\\Media\\Black:0|t|cffff2020（原名 骗子 张三）|r]")

    local items = W.UnitMenu("MENU_UNIT_FRIEND", { name = "老实 王五", lineID = 8 })
    menuItem(items, "移出黑名单").choose()
    has(W.prints[#W.prints], "已把 骗子 张三 移出黑名单")
end)

test("an invite carrying only the first name is not mistaken for a rename", function()
    fresh()
    W.lineGUIDs[5] = "Player-ROGUE-3"
    blacklist("毛人 王五", "", 5)
    W.Fire("PARTY_INVITE_REQUEST", "毛人", false, false, false, true, false, false, "Player-ROGUE-3", false)
    eq(W.Warnings()[1], "黑名单玩家 毛人 王五 邀请你组队：未填写原因")
end)

test("the blacklist is account-wide and marks names in the archive too", function()
    fresh()
    blacklist("骗子 张三", "骗子")
    W.Chat("SAY", "便宜卖金", "骗子 张三")
    W.player = "白鹭 晚晴"
    W.Reload()
    W.Chat("SAY", "又来了", "骗子 张三")
    local line = search("")[1]
    has(line, "|Hplayer:骗子 张三|h[骗子 张三 |TInterface\\AddOns\\ChatArchive\\Media\\Black:0|t]|h")
    W.Run(ChatArchiveFrame.Results, "OnHyperlinkEnter", "player:骗子 张三")
    eq(GameTooltip.lines[3], "骗子")
    eq(W.ChatName("CHAT_MSG_SAY", "骗子", "骗子 张三", nil), "骗子 |TInterface\\AddOns\\ChatArchive\\Media\\Black:0|t")
end)

local function openBlacklist()
    search("")
    W.Run(ChatArchiveFrame.BlacklistButton, "OnClick")
    W.Run(ChatArchiveFrame.Blacklist.Tabs.black, "OnClick")
    return ChatArchiveFrame.Blacklist
end

local function typeInto(box, text)
    box:SetText(text)
    W.Run(box, "OnTextChanged", true)
end

local function listLines(panel)
    local out = {}
    for _, m in ipairs(panel.List.messages) do out[#out + 1] = m.text end
    return out
end

test("the blacklist page adds a player by typed name, offering names from the archive and friends", function()
    fresh()
    W.Chat("CHANNEL", "收金", "骗子 张三", { channelBaseName = "交易", guid = "Player-WARRIOR-9" })
    W.Chat("SAY", "你好", "骗术师 李", { guid = "Player-MAGE-8" })
    W.friendList = { { name = "骗了我的朋友", guid = "Player-HUNTER-4" } }
    local panel = openBlacklist()
    eq(panel:IsShown(), true)
    eq(ChatArchiveFrame.Results:IsShown(), false)
    eq(ChatArchiveFrame.BlacklistButton:GetText(), "返回")
    eq(panel.Note:GetText(), "按名字拉黑只认这个名字：对方改名后会认不出，名字换了主人也可能认错人。")

    typeInto(panel.Name, "骗")
    eq(panel.Suggestions[1].label:GetText(), "骗了我的朋友")
    eq(panel.Suggestions[2].label:GetText(), "骗子 张三")
    eq(panel.Suggestions[3].label:GetText(), "骗术师 李")
    eq(panel.Suggestions[4]:IsShown(), false)
    W.Run(panel.Suggestions[2], "OnClick")
    eq(panel.Name:GetText(), "骗子 张三")
    eq(panel.Suggestions[1]:IsShown(), false)

    panel.Reason:SetText("交易频道骗金")
    W.prints = {}
    W.Run(panel.Add, "OnClick")
    has(W.prints[1], "已把 骗子 张三 加入黑名单")
    has(W.prints[2], "按名字拉黑只认这个名字")
    local lines = listLines(panel)
    eq(#lines, 1)
    has(lines[1], "|Haddon:ChatArchive:unlist:black:骗子 张三|h[移出]|h")
    has(lines[1], "|Hplayer:骗子 张三|h[骗子 张三]|h：|cff80808011-20 林风 远行：|r交易频道骗金")
    has(lines[1], "按名字识别")
    has(panel.Status:GetText(), "黑名单共 1 人")
    eq(panel.Name:GetText(), "")
end)

test("an entry shows the player's race and class, in the class colour, on the lists page and on hover", function()
    fresh()
    W.lineGUIDs[77] = "Player-WARRIOR-9"
    W.races["Player-WARRIOR-9"] = "人类"
    blacklist("骗子 张三", "拍卖行骗金", 77)
    W.Slash("black")
    has(listLines(ChatArchiveFrame.Blacklist)[1], "[骗子 张三]|h |cffc69b6d人类 战士|r：")
    W.Run(ChatFrame1, "OnHyperlinkEnter", "player:骗子 张三:77:SAY")
    eq(GameTooltip.lines[1], "骗子 张三 |cffc69b6d人类 战士|r")
end)

test("an entry the client could not describe when added gets its race and class once it can", function()
    fresh()
    local panel = openBlacklist()
    typeInto(panel.Name, "骗子 张三")
    panel.Reason:SetText("x")
    W.Run(panel.Add, "OnClick")
    hasNot(listLines(panel)[1], "|r：", "typed by name: no GUID, nothing to ask")
    -- An entry from before race and class were kept.
    W.races["Player-MAGE-8"] = "侏儒"
    W.Login({ version = 1, lists = { black = {
        ["某 人"] = { at = W.now, by = "林风 远行", guid = "Player-MAGE-8", notes = { { text = "x", at = W.now, by = "林风 远行" } } },
    } } })
    W.Slash("black")
    has(listLines(ChatArchiveFrame.Blacklist)[1], "[某 人]|h |cff3fc7eb侏儒 法师|r：", "filled in from the GUID")
end)

test("an entry typed by name asks /who for that name, and takes its race and class from the answer", function()
    fresh()
    local panel = openBlacklist()
    typeInto(panel.Name, "骗子 张三")
    panel.Reason:SetText("x")
    W.Run(panel.Add, "OnClick")
    eq(W.whoQueries[1], "n-骗子-张三", "an exact query, made on the click")
    W.who = { { fullName = "路人 甲", raceStr = "人类", classStr = "法师", filename = "MAGE", level = 9 } }
    W.Fire("WHO_LIST_UPDATE")
    hasNot(listLines(panel)[1], "法师", "someone else's answer changes nothing")
    W.who = { { fullName = "骗子 张三", raceStr = "兽人", classStr = "战士", filename = "WARRIOR", level = 30 } }
    W.Fire("WHO_LIST_UPDATE")
    has(listLines(panel)[1], "[骗子 张三]|h |cffc69b6d兽人 战士|r：")
    W.lineGUIDs[78] = "Player-MAGE-78"
    blacklist("别的 人", "y", 78)
    eq(#W.whoQueries, 1, "an entry with a GUID needs no /who")
end)

test("an older entry typed by name asks /who when it is opened for editing", function()
    fresh()
    W.Login({ version = 1, lists = { note = {
        ["某 人"] = { at = W.now, by = "林风 远行", notes = { { text = "x", at = W.now, by = "林风 远行" } } },
    } } })
    W.Slash("note")
    W.Run(ChatArchiveFrame.Blacklist.List, "OnHyperlinkClick", "addon:ChatArchive:edit:note:某 人", "[编辑]", "LeftButton")
    eq(W.whoQueries[1], "n-某-人")
end)

test("an entry added by name only ever matches that name, never a GUID", function()
    fresh()
    W.Chat("SAY", "很久以前", "骗子 张三", { guid = "Player-ROGUE-1" })
    local panel = openBlacklist()
    typeInto(panel.Name, "  骗子   张三 ")
    W.Run(panel.Reason, "OnEnterPressed")
    has(listLines(panel)[1], "|Hplayer:骗子 张三|h")

    eq(W.ChatName("CHAT_MSG_SAY", "骗子", "骗子 张三", "Player-ROGUE-2"), "骗子 |TInterface\\AddOns\\ChatArchive\\Media\\Black:0|t", "whoever holds the name")
    eq(W.ChatName("CHAT_MSG_SAY", "改名者", "改名者 甲", "Player-ROGUE-1"), "改名者", "not tied to the archive's GUID")
    eq(W.ChatName("CHAT_MSG_SAY", "改名者", "改名者 甲", "Player-ROGUE-2"), "改名者", "nor to a GUID seen with the name later")
    W.party.party1 = { name = "骗子", surname = "张三", guid = "Player-ROGUE-3" }
    W.Fire("GROUP_ROSTER_UPDATE")
    eq(W.Warnings()[1], "黑名单玩家 骗子 张三 在你的队伍里：未填写原因")
    W.Run(ChatArchiveFrame.BlacklistButton, "OnClick")
    W.Run(ChatArchiveFrame.BlacklistButton, "OnClick")
    has(listLines(panel)[1], "按名字识别")
end)

test("right-clicking a name without a chat line warns that it blacklists by name", function()
    fresh()
    menuItem(W.UnitMenu("MENU_UNIT_FRIEND", { name = "档案里的人" }), "加入黑名单").choose()
    has(ChatArchiveNoteDialog.Warning:GetText(), "按名字拉黑只认这个名字")
    fillDialog("")
    W.lineGUIDs[3] = "Player-ROGUE-1"
    menuItem(W.UnitMenu("MENU_UNIT_FRIEND", { name = "聊天里的人", lineID = 3 }), "加入黑名单").choose()
    eq(ChatArchiveNoteDialog.Warning:GetText(), "")
    fillDialog("")
    has(W.ChatName("CHAT_MSG_SAY", "换名", "换名 了", "Player-ROGUE-1"), "原名 聊天里的人", "kept the chat line's GUID")
end)

test("an empty name is refused and the list's remove link takes a player off", function()
    fresh()
    local panel = openBlacklist()
    W.Run(panel.Add, "OnClick")
    has(panel.Status:GetText(), "请先输入玩家名字")
    typeInto(panel.Name, "甲 乙")
    W.Run(panel.Add, "OnClick")
    typeInto(panel.Name, "丙 丁")
    W.Run(panel.Add, "OnClick")
    eq(#listLines(panel), 2)
    W.Run(panel.List, "OnHyperlinkClick", "addon:ChatArchive:unlist:black:甲 乙", "[移出]", "LeftButton")
    local lines = listLines(panel)
    eq(#lines, 1)
    has(lines[1], "丙 丁")
    W.Run(panel.List, "OnHyperlinkClick", "player:丙 丁", "[丙 丁]", "LeftButton")
    eq(W.itemRefCalls[#W.itemRefCalls].frame, DEFAULT_CHAT_FRAME, "names in the list still whisper")
end)

test("/cha black opens the blacklist page; Back returns to the search", function()
    fresh()
    W.Slash("black")
    eq(ChatArchiveFrame.Blacklist:IsShown(), true)
    W.Run(ChatArchiveFrame.BlacklistButton, "OnClick")
    eq(ChatArchiveFrame.Blacklist:IsShown(), false)
    eq(ChatArchiveFrame.Results:IsShown(), true)
    W.Run(ChatArchiveFrame.SettingsButton, "OnClick")
    eq(ChatArchiveFrame.Settings:IsShown(), true)
    W.Run(ChatArchiveFrame.BlacklistButton, "OnClick")
    eq(ChatArchiveFrame.Settings:IsShown(), false, "one page at a time")
    eq(ChatArchiveFrame.Blacklist:IsShown(), true)
end)

test("once tied to a GUID, the entry follows that player, not the name", function()
    fresh()
    W.lineGUIDs[7] = "Player-ROGUE-1"
    blacklist("骗子 张三", "骗金", 7)
    eq(W.ChatName("CHAT_MSG_SAY", "骗子", "骗子 张三", "Player-ROGUE-2"), "骗子", "someone else took the name")
    eq(W.ChatName("CHAT_MSG_SAY", "新号", "新号 乙", "Player-ROGUE-1"), "新号 |TInterface\\AddOns\\ChatArchive\\Media\\Black:0|t|cffff2020（原名 骗子 张三）|r")
    W.party.party1 = { name = "骗子", surname = "张三", guid = "Player-ROGUE-2" }
    W.Fire("GROUP_ROSTER_UPDATE")
    eq(#W.Warnings(), 0)
end)

test("archive lines are marked by the GUID that spoke them", function()
    fresh()
    W.lineGUIDs[7] = "Player-ROGUE-1"
    W.Chat("SAY", "骗子以前说的", "骗子 张三", { guid = "Player-ROGUE-1" })
    blacklist("骗子 张三", "骗金", 7)
    W.Chat("SAY", "改名后说的", "老实 王五", { guid = "Player-ROGUE-1" })
    W.Chat("SAY", "新主人说的", "骗子 张三", { guid = "Player-ROGUE-2" })
    local lines = search("")
    has(lines[1], "[骗子 张三 |TInterface\\AddOns\\ChatArchive\\Media\\Black:0|t]")
    has(lines[2], "[老实 王五 |TInterface\\AddOns\\ChatArchive\\Media\\Black:0|t|cffff2020（原名 骗子 张三）|r]")
    has(lines[3], "|h[骗子 张三]|h", "the name's new owner is not marked")
end)

-- Good deeds --------------------------------------------------------------------------------------

local function noteGood(name, text, lineID)
    record("good", name, text, lineID, "记下 " .. name .. " 做的好事")
end

test("good deeds collect under one player, show a green mark and every deed on hover", function()
    fresh()
    W.lineGUIDs[11] = "Player-PRIEST-7"
    noteGood("好心 人", "免费帮我开了门", 11)
    has(W.prints[#W.prints], "已记下 好心 人 做的好事")
    W.now = W.now + 86400
    noteGood("好心 人", "送了我一组绷带", 11)

    eq(W.ChatName("CHAT_MSG_SAY", "好心", "好心 人", "Player-PRIEST-7"), "好心 |TInterface\\AddOns\\ChatArchive\\Media\\Good:0|t")
    eq(W.ChatName("CHAT_MSG_SAY", "改名了", "改名 了", "Player-PRIEST-7"), "改名了 |TInterface\\AddOns\\ChatArchive\\Media\\Good:0|t|cff20ff60（原名 好心 人）|r")

    W.Run(ChatFrame1, "OnHyperlinkEnter", "player:好心 人:11:SAY")
    eq(GameTooltip.lines[2], "好人记录")
    eq(GameTooltip.lines[3], "送了我一组绷带", "newest first")
    eq(GameTooltip.lines[4], "2026-11-21 由 林风 远行 记录")
    eq(GameTooltip.lines[5], "免费帮我开了门")
    eq(GameTooltip.lines[6], "2026-11-20 由 林风 远行 记录")

    local items = W.UnitMenu("MENU_UNIT_FRIEND", { name = "好心 人", lineID = 11 })
    menuItem(items, "移出好人记录")
    menuItem(items, "加入黑名单")
    eq(#W.Warnings(), 0)
    W.party.party1 = { name = "好心", surname = "人", guid = "Player-PRIEST-7" }
    W.Fire("GROUP_ROSTER_UPDATE")
    eq(#W.Warnings(), 0, "good deeds never warn")
end)

test("the lists page has a good-deeds tab for typed names, with the same by-name warning", function()
    fresh()
    local panel = openBlacklist()
    W.Run(panel.Tabs.good, "OnClick")
    eq(panel.Add:GetText(), "记下")
    has(panel.Note:GetText(), "按名字记录只认这个名字")
    typeInto(panel.Name, "热心 玩家")
    panel.Reason:SetText("带我做了精英任务")
    W.Run(panel.Add, "OnClick")
    typeInto(panel.Name, "热心 玩家")
    panel.Reason:SetText("还送了药水")
    W.Run(panel.Add, "OnClick")
    local lines = listLines(panel)
    eq(#lines, 1)
    has(lines[1], "|Haddon:ChatArchive:unlist:good:热心 玩家|h[移出]|h")
    has(lines[1], "还送了药水；")
    has(lines[1], "带我做了精英任务")
    has(panel.Status:GetText(), "好人记录共 1 人")
    W.Run(panel.Tabs.black, "OnClick")
    eq(#listLines(panel), 0, "the blacklist is a separate list")
    W.Run(panel.Tabs.good, "OnClick")
    W.Run(panel.List, "OnHyperlinkClick", "addon:ChatArchive:unlist:good:热心 玩家", "[移出]", "LeftButton")
    eq(#listLines(panel), 0)
    W.Slash("good")
    eq(ChatArchiveFrame.Blacklist.Add:GetText(), "记下")
end)

test("whisper windows opened later also show the list tooltip", function()
    fresh()
    W.lineGUIDs[4] = "Player-ROGUE-4"
    blacklist("密语 骗子", "骗金", 4)
    local window = FCF_OpenTemporaryWindow("WHISPER", "密语 骗子")
    W.Run(window, "OnHyperlinkEnter", "player:密语 骗子:4:WHISPER")
    eq(GameTooltip.lines[2], "黑名单")
end)

-- Notes ---------------------------------------------------------------------------------------------

local NOTE = "|TInterface\\AddOns\\ChatArchive\\Media\\Note:0|t"

local function note(name, text, lineID)
    record("note", name, text, lineID, "记下关于 " .. name .. " 的一件事")
end

test("with Daylight UI, ChatArchive's windows wear its look, and the lines its chat's font", function()
    fresh()
    W.daylight = true
    W.Login(nil)
    W.FlushTimers()
    W.Run(ChatArchiveChatButton, "OnClick")
    eq(W.skinned.window[ChatArchiveFrame], true, "Daylight UI's window shell")
    eq(W.skinned.auto[ChatArchiveFrame], true, "its buttons, boxes, dropdowns and switches")
    local file, size, flags = DEFAULT_CHAT_FRAME:GetFont()
    for _, lines in ipairs({ ChatArchiveFrame.Results, ChatArchiveFrame.Blacklist.List }) do
        eq(lines.fontFile, file, "the chat's font")
        eq(lines.fontSize, size, "its size")
        eq(lines.fontFlags, flags, "its outline")
    end
    eq(W.skinned.controls[ChatArchiveFrame.Reset], true)

    W.Chat("CHANNEL", "有人吗", "路人 甲", { channelName = "5. 大脚世界频道", channelBaseName = "大脚世界频道" })
    W.Run(ChatArchiveFrame.SettingsButton, "OnClick")
    W.Run(ChatArchiveFrame.Settings, "OnShow")
    local check = ChatArchiveFrame.Settings.channelChecks[1]
    eq(check.label:GetText(), "大脚世界频道")
    eq(W.skinned.controls[check], true, "a channel's switch made when the settings page opens")

    ChatArchiveFrame:Hide()
    DEFAULT_CHAT_FRAME:SetFont(file, 18, flags)
    W.Run(ChatArchiveChatButton, "OnClick")
    eq(ChatArchiveFrame.Results.fontSize, 18, "a changed chat size shows on the next open")

    W.lineGUIDs[5] = "Player-4373-00000005"
    note("某 人", "一件事", 5)
    eq(W.skinned.window[ChatArchiveNoteDialog], true, "windows made later too")
    W.Slash("share")
    eq(W.skinned.window[ChatArchiveShareFrame], true)
end)

test("with Daylight UI's chat box, the archive wears the chat panel's look and the box's font; dialogs the window look", function()
    fresh()
    W.daylight, W.daylightBox = true, true
    W.Login(nil)
    W.FlushTimers()
    W.Run(ChatArchiveChatButton, "OnClick")
    local panel = DaylightUI.API.GetFrame("chat")
    local opts = W.shells[ChatArchiveFrame].opts
    eq(opts.look, "Chat", "the chat panel's own look, not the skinned windows'")
    eq(opts.bgAlpha, 0.6, "its background")
    eq(opts.panel, true)
    eq(opts.window, nil)
    eq(opts.borderColor, nil, "not the accent a hover lit on the chat's border")
    local box = DaylightUI.API.ChatLines("main")
    for _, lines in ipairs({ ChatArchiveFrame.Results, ChatArchiveFrame.Blacklist.List }) do
        eq(lines.fontFile, box.fontFile, "the font the chat box shows, not the hidden game chat frame's")
        eq(lines.fontSize, 14)
        eq(lines.fontFlags, "")
        eq(lines.shadowY, -1, "its shadow")
        eq(lines.shadowColor[4], 0.9)
        eq(lines.spacing, 2, "its line spacing")
    end

    ChatArchiveFrame:Hide()
    W.shells[panel].opts = { look = "Chat", bgAlpha = 0.3, panel = true, flat = true, borderPx = 1 }
    box:SetFont(box.fontFile, 16, "OUTLINE")
    W.Run(ChatArchiveChatButton, "OnClick")
    eq(W.shells[ChatArchiveFrame].opts.bgAlpha, 0.3, "a changed chat look shows on the next open")
    eq(W.shells[ChatArchiveFrame].opts.borderPx, 1)
    eq(ChatArchiveFrame.Results.fontSize, 16)
    eq(ChatArchiveFrame.Results.fontFlags, "OUTLINE")

    W.lineGUIDs[5] = "Player-4373-00000005"
    note("某 人", "一件事", 5)
    eq(W.shells[ChatArchiveNoteDialog].opts.window, "Skins", "a dialog keeps Daylight UI's window look")
end)

test("the character menu keeps to the window's right edge, whatever the channel filter reads", function()
    fresh()
    W.Chat("CHANNEL", "有人吗", "路人 甲", { channelName = "5. 大脚世界频道 42", channelBaseName = "大脚世界频道 42" })
    search("in:大脚世界频道 42")
    local chars, channels = ChatArchiveFrame.Characters, ChatArchiveFrame.Channels
    local p = chars.points[1]
    eq(#chars.points, 1)
    eq(p.point .. " " .. p.relPoint, "RIGHT RIGHT")
    eq(p.rel, ChatArchiveFrame.Sender, "under the sender box, at the right edge")
    eq(p.y, -26)
    local right = channels.points[2]
    eq(right.point .. " " .. right.relPoint, "RIGHT LEFT")
    eq(right.rel, chars, "the channel filter ends where the character menu starts")
    eq(channels.resizeToText, false, "and does not grow with a long channel name")
end)

local function linesOf(text)
    local out = {}
    for line in (text .. "\n"):gmatch("(.-)\n") do out[#out + 1] = line end
    return out
end

test("the archive's results copy as plain text, already selected, from the search page only", function()
    fresh()
    W.Chat("GUILD", "谁要 |cffa335ee|Hitem:19019|h[Thunderfury]|h|r 便宜卖", "阿尔萨斯")
    W.Fire("CHAT_MSG_SAY", W.Secret(), W.Secret(), "", "", "", "", 0, 0, "", 0, 5, W.Secret(), 0)
    W.lineGUIDs[6] = "Player-MAGE-6"
    note("吉安娜", "借过 5 金", 6)
    W.Chat("WHISPER", "在吗", "吉安娜", { lineID = 6, guid = "Player-MAGE-6" })
    search("")
    W.Run(ChatArchiveFrame.Copy, "OnClick")
    eq(ChatArchiveCopyFrame:IsShown(), true)
    local edit = ChatArchiveCopyFrame.Edit
    local lines = linesOf(edit:GetText())
    eq(#lines, 3)
    eq(lines[1], "2026-11-20 21:00 [公会] [阿尔萨斯]：谁要 [Thunderfury] 便宜卖", "links as their words, no colours")
    has(lines[2], "2026-11-20 21:00 有 1 条消息未能记录")
    eq(lines[3], "2026-11-20 21:00 [吉安娜]悄悄地说：在吗", "no list mark")
    eq(ChatArchiveCopyFrame.Hint:GetText(), "已选中 3 条，按 Ctrl+C 复制。")
    eq(rawget(edit, "focused") and rawget(edit, "highlighted"), true, "selected, ready to copy")
    local copied = edit:GetText()
    edit:SetText("x")
    W.Run(edit, "OnTextChanged", true)
    eq(edit:GetText(), copied, "a key pressed changes nothing")
    search("不存在的词")
    eq(ChatArchiveFrame.Copy:IsEnabled(), false, "nothing to copy")
    W.Run(ChatArchiveFrame.Reset, "OnClick")
    eq(ChatArchiveFrame.Copy:IsEnabled(), true)
    W.Run(ChatArchiveFrame.SettingsButton, "OnClick")
    eq(ChatArchiveFrame.Copy:IsShown(), false)
end)

test("a long result copies the lines around the one in view", function()
    fresh()
    W.Chat("GUILD", "最早的一句", "阿尔萨斯")
    for i = 1, 600 do W.Chat("SAY", "第" .. i .. "句", "路人") end
    search("")
    W.Run(ChatArchiveFrame.Copy, "OnClick")
    local lines = linesOf(ChatArchiveCopyFrame.Edit:GetText())
    eq(#lines, 500)
    has(lines[500], "第600句", "at the newest, the newest lines")
    eq(ChatArchiveCopyFrame.Hint:GetText(), "已选中当前位置前后的 500 条（共 601 条），按 Ctrl+C 复制。")
    ChatArchiveFrame.Results:ScrollToTop()
    W.Run(ChatArchiveFrame.Copy, "OnClick")
    lines = linesOf(ChatArchiveCopyFrame.Edit:GetText())
    has(lines[1], "最早的一句", "scrolled to the oldest, the oldest lines")
    has(lines[500], "第499句")
end)

test("with Daylight UI, the copy window wears its look, and its text the chat's font", function()
    fresh()
    W.daylight = true
    W.Login(nil)
    W.FlushTimers()
    W.Chat("SAY", "复制我", "路人")
    W.Run(ChatArchiveChatButton, "OnClick")
    W.Run(ChatArchiveFrame.Copy, "OnClick")
    eq(W.skinned.window[ChatArchiveCopyFrame], true)
    eq(ChatArchiveCopyFrame.Edit.fontSize, select(2, DEFAULT_CHAT_FRAME:GetFont()))
end)

test("without Daylight UI the windows keep the game's look and font", function()
    fresh()
    DEFAULT_CHAT_FRAME:SetFont("Fonts\\ARHei.ttf", 16, "")
    W.Slash("")
    eq(ChatArchiveFrame:IsShown(), true)
    for _, lines in ipairs({ ChatArchiveFrame.Results, ChatArchiveFrame.Blacklist.List }) do
        eq(rawget(lines, "fontFile"), nil, "the game's chat font object, untouched")
        eq(rawget(lines, "fontSize"), nil)
    end
    eq(W.skinned, nil)
end)

test("notes collect under a player, with a blue memo mark and every note on hover, and never warn", function()
    fresh()
    W.lineGUIDs[21] = "Player-MAGE-21"
    note("路过 的人", "跟我借过 5 金", 21)
    has(W.prints[#W.prints], "已记下关于 路过 的人 的一件事")
    W.now = W.now + 86400
    note("路过 的人", "说下周还", 21)

    eq(W.ChatName("CHAT_MSG_SAY", "路过", "路过 的人", "Player-MAGE-21"), "路过 " .. NOTE)
    eq(W.ChatName("CHAT_MSG_SAY", "新名", "新名 字", "Player-MAGE-21"), "新名 " .. NOTE .. "|cff66bbff（原名 路过 的人）|r")

    W.Run(ChatFrame1, "OnHyperlinkEnter", "player:路过 的人:21:SAY")
    eq(GameTooltip.lines[2], "记事")
    eq(GameTooltip.lines[3], "说下周还")
    eq(GameTooltip.lines[5], "跟我借过 5 金")

    local items = W.UnitMenu("MENU_UNIT_FRIEND", { name = "路过 的人", lineID = 21 })
    menuItem(items, "移出记事")
    menuItem(items, "记一件好事")
    menuItem(items, "加入黑名单")
    W.party.party1 = { name = "路过", surname = "的人", guid = "Player-MAGE-21" }
    W.Fire("GROUP_ROSTER_UPDATE")
    eq(#W.Warnings(), 0)
end)

test("the note dialog is a roomy multi-line box: one note per line, Ctrl+Enter saves, Escape cancels", function()
    fresh()
    W.lineGUIDs[9] = "Player-MAGE-9"
    menuItem(W.UnitMenu("MENU_UNIT_FRIEND", { name = "长篇 大论", lineID = 9 }), "记一件事").choose()
    local dialog = ChatArchiveNoteDialog
    eq(dialog.width, 460)
    eq(dialog.Edit:GetMaxLetters(), 500)
    eq(dialog.Edit.Instructions:GetText(), "记下什么事（一行一条，Ctrl+回车保存）")
    dialog.Edit:SetText("第一件")
    W.Run(dialog.Edit, "OnEnterPressed")
    eq(dialog:IsShown(), true, "Enter starts a new line")
    dialog.Edit:Insert("第二件")
    W.ctrl = true
    W.Run(dialog.Edit, "OnEnterPressed")
    W.ctrl = nil
    eq(dialog:IsShown(), false)
    W.Run(ChatFrame1, "OnHyperlinkEnter", "player:长篇 大论:9:SAY")
    eq(GameTooltip.lines[3], "第二件")
    eq(GameTooltip.lines[5], "第一件")

    menuItem(W.UnitMenu("MENU_UNIT_FRIEND", { name = "长篇 大论", lineID = 9 }), "编辑记事").choose()
    dialog.Edit:SetText("不保存")
    W.Run(dialog.Edit, "OnEscapePressed")
    eq(dialog:IsShown(), false)
    W.Run(ChatFrame1, "OnHyperlinkEnter", "player:长篇 大论:9:SAY")
    eq(GameTooltip.lines[3], "第二件", "escape saved nothing")
end)

test("a listed player's menu offers editing: the notes come back one per line; an edited line keeps who wrote it and when, and says who changed it when", function()
    fresh()
    W.lineGUIDs[21] = "Player-MAGE-21"
    W.player = "白鹭 晚晴"
    W.Reload()
    note("路过 的人", "跟我借过 5 金", 21)
    W.now = W.now + 86400
    note("路过 的人", "说下周还", 21)

    local items = W.UnitMenu("MENU_UNIT_FRIEND", { name = "路过 的人", lineID = 21 })
    for _, item in ipairs(items) do
        if item.text == "记一件事" then error("a listed player is edited, not added again") end
    end
    menuItem(items, "编辑记事").choose()
    local dialog = ChatArchiveNoteDialog
    eq(dialog.title, "编辑关于 路过 的人 的记事")
    eq(dialog.Warning:GetText(), "")
    eq(dialog.Edit:GetText(), "说下周还\n跟我借过 5 金", "newest first, one per line")

    W.player = "林风 远行"
    W.Reload()
    W.now = W.now + 86400
    menuItem(W.UnitMenu("MENU_UNIT_FRIEND", { name = "路过 的人", lineID = 21 }), "编辑记事").choose()
    dialog = ChatArchiveNoteDialog
    dialog.Edit:SetText("已经还了\n\n跟我借过 5 金")
    W.Run(dialog.Accept, "OnClick")
    has(W.prints[#W.prints], "已更新关于 路过 的人 的记事")

    W.Run(ChatFrame1, "OnHyperlinkEnter", "player:路过 的人:21:SAY")
    local lines = GameTooltip.lines
    eq(lines[3], "已经还了")
    eq(lines[4], "2026-11-21 由 白鹭 晚晴 记录，2026-11-22 由 林风 远行 修改", "changed in place")
    eq(lines[5], "跟我借过 5 金")
    eq(lines[6], "2026-11-20 由 白鹭 晚晴 记录", "an untouched line keeps its day and character")
    eq(lines[7], nil)

    W.now = W.now + 86400
    record("note", "路过 的人", "又借了 3 金", 21)
    menuItem(W.UnitMenu("MENU_UNIT_FRIEND", { name = "路过 的人", lineID = 21 }), "编辑记事").choose()
    eq(ChatArchiveNoteDialog.Edit:GetText(), "又借了 3 金\n已经还了\n跟我借过 5 金")
    W.now = W.now + 86400
    fillDialog("又借了 3 金，也还了\n已经还了\n跟我借过 5 金")
    W.Run(ChatFrame1, "OnHyperlinkEnter", "player:路过 的人:21:SAY")
    eq(GameTooltip.lines[4], "2026-11-23 由 林风 远行 记录，2026-11-24 修改", "the writer's own change names no one twice")
end)

test("saving a note unchanged, or with its lines reordered, changes no date", function()
    fresh()
    W.lineGUIDs[21] = "Player-MAGE-21"
    note("路过 的人", "第一件", 21)
    W.now = W.now + 86400
    note("路过 的人", "第二件", 21)
    W.now = W.now + 86400
    menuItem(W.UnitMenu("MENU_UNIT_FRIEND", { name = "路过 的人", lineID = 21 }), "编辑记事").choose()
    fillDialog("第一件\n第二件")
    W.Run(ChatFrame1, "OnHyperlinkEnter", "player:路过 的人:21:SAY")
    eq(GameTooltip.lines[4], "2026-11-21 由 林风 远行 记录")
    eq(GameTooltip.lines[6], "2026-11-20 由 林风 远行 记录")
    W.Slash("note")
    has(listLines(ChatArchiveFrame.Blacklist)[1], "最后修改 2026-11-21）", "the second note's day, not the save's")
end)

test("a save that adds a line and changes another cannot tell which was changed: the changed one is new", function()
    fresh()
    W.lineGUIDs[21] = "Player-MAGE-21"
    note("路过 的人", "原来的", 21)
    W.now = W.now + 86400
    menuItem(W.UnitMenu("MENU_UNIT_FRIEND", { name = "路过 的人", lineID = 21 }), "编辑记事").choose()
    fillDialog("新加的\n改过的")
    W.Run(ChatFrame1, "OnHyperlinkEnter", "player:路过 的人:21:SAY")
    eq(GameTooltip.lines[4], "2026-11-21 由 林风 远行 记录")
    eq(GameTooltip.lines[6], "2026-11-21 由 林风 远行 记录")
end)

test("the lists page shows when each player was added and last changed, and each note's change", function()
    fresh()
    W.lineGUIDs[21] = "Player-MAGE-21"
    note("路过 的人", "跟我借过 5 金", 21)
    W.Slash("note")
    local panel = ChatArchiveFrame.Blacklist
    has(listLines(panel)[1], "（2026-11-20 由 林风 远行 加入）")
    W.now = W.now + 86400
    W.player = "白鹭 晚晴"
    W.Reload()
    menuItem(W.UnitMenu("MENU_UNIT_FRIEND", { name = "路过 的人", lineID = 21 }), "编辑记事").choose()
    fillDialog("跟我借过 5 金，已还")
    W.Slash("note")
    panel = ChatArchiveFrame.Blacklist
    local row = listLines(panel)[1]
    has(row, "|cff80808011-20 林风 远行，11-21 白鹭 晚晴 改：|r跟我借过 5 金，已还")
    has(row, "（2026-11-20 由 林风 远行 加入，最后修改 2026-11-21）")
    W.now = W.now + 86400
    record("note", "路过 的人", "第二件", 21)
    W.now = W.now + 86400
    menuItem(W.UnitMenu("MENU_UNIT_FRIEND", { name = "路过 的人", lineID = 21 }), "编辑记事").choose()
    fillDialog("第二件")
    W.Slash("note")
    has(listLines(ChatArchiveFrame.Blacklist)[1], "最后修改 2026-11-23", "removing a note is a change")
end)

test("the lists page has an edit link on every row", function()
    fresh()
    W.Slash("good")
    local panel = ChatArchiveFrame.Blacklist
    typeInto(panel.Name, "热心 玩家")
    panel.Reason:SetText("带我做了任务")
    W.Run(panel.Add, "OnClick")
    local row = listLines(panel)[1]
    has(row, "|Haddon:ChatArchive:edit:good:热心 玩家|h[编辑]|h")
    W.Run(panel.List, "OnHyperlinkClick", "addon:ChatArchive:edit:good:热心 玩家", "[编辑]", "LeftButton")
    eq(ChatArchiveNoteDialog.title, "编辑 热心 玩家 做的好事")
    eq(ChatArchiveNoteDialog.Edit:GetText(), "带我做了任务")
    fillDialog("带我做了任务，还送了药水")
    has(listLines(panel)[1], "带我做了任务，还送了药水")
end)

test("the lists page's tabs read good deeds, notes, blacklist; a bar marks the page shown, every tab stays live", function()
    fresh()
    search("")
    W.Run(ChatArchiveFrame.BlacklistButton, "OnClick")
    local panel = ChatArchiveFrame.Blacklist
    eq(panel.Status:GetText(), "好人记录共 0 人", "opens on the first tab")
    local tabs = { panel.Tabs.good, panel.Tabs.note, panel.Tabs.black }
    eq(tabs[1].points[1].point, "TOPLEFT")
    eq(tabs[2].points[1].rel, tabs[1])
    eq(tabs[3].points[1].rel, tabs[2])
    eq(panel.TabBar.points[1].rel, panel.Tabs.good)
    W.Run(panel.Tabs.black, "OnClick")
    eq(panel.TabBar.points[1].rel, panel.Tabs.black)
    for _, tab in ipairs(tabs) do eq(tab:IsEnabled(), true, "never greyed out") end
    eq(ChatArchiveFrame.SettingsButton.points[1].point, "BOTTOMRIGHT", "the window's buttons on its bottom bar")
end)

test("right-clicking the chat button opens any of the three lists directly", function()
    fresh()
    W.Run(ChatArchiveChatButton, "OnClick", "RightButton")
    local items = W.ContextMenu()
    eq(#items, 3)
    eq(items[1].text, "好人")
    eq(items[2].text, "记事")
    eq(items[3].text, "黑名单")
    items[2].choose()
    eq(ChatArchiveFrame:IsShown(), true)
    eq(ChatArchiveFrame.Blacklist:IsShown(), true)
    eq(ChatArchiveFrame.Blacklist.Add:GetText(), "记下")
    eq(ChatArchiveFrame.Blacklist.Status:GetText(), "记事共 0 人")
    W.Run(ChatArchiveChatButton, "OnClick", "LeftButton")
    eq(ChatArchiveFrame:IsShown(), false, "left click still toggles the search window")
end)

test("the lists page has a notes tab, and /cha note opens it", function()
    fresh()
    W.Slash("note")
    local panel = ChatArchiveFrame.Blacklist
    eq(panel:IsShown(), true)
    has(panel.Note:GetText(), "按名字记录只认这个名字")
    typeInto(panel.Name, "某个 玩家")
    panel.Reason:SetText("拍卖行压价")
    W.Run(panel.Add, "OnClick")
    local lines = listLines(panel)
    eq(#lines, 1)
    has(lines[1], "|Haddon:ChatArchive:unlist:note:某个 玩家|h[移出]|h")
    has(lines[1], "拍卖行压价")
    has(panel.Status:GetText(), "记事共 1 人")
    W.Run(panel.Tabs.good, "OnClick")
    eq(#listLines(panel), 0, "notes are their own list")
end)

test("each note says which of the account's characters wrote it, on hover and on the lists page", function()
    fresh()
    W.lineGUIDs[31] = "Player-MAGE-31"
    W.player = "白鹭 晚晴"
    W.Reload()
    note("借钱 的人", "跟白鹭借了 3 金", 31)
    W.now = W.now + 86400
    W.player = "林风 远行"
    W.Reload()
    note("借钱 的人", "又跟林风借了 5 金", 31)
    blacklist("借钱 的人", "", 31)

    W.Run(ChatFrame1, "OnHyperlinkEnter", "player:借钱 的人:31:SAY")
    local lines = GameTooltip.lines
    eq(lines[2], "黑名单")
    eq(lines[3], "未填写原因")
    eq(lines[4], "2026-11-21 由 林风 远行 加入", "an entry without notes says who added it")
    eq(lines[5], "记事")
    eq(lines[6], "又跟林风借了 5 金")
    eq(lines[7], "2026-11-21 由 林风 远行 记录")
    eq(lines[8], "跟白鹭借了 3 金")
    eq(lines[9], "2026-11-20 由 白鹭 晚晴 记录")

    W.Slash("note")
    local row = listLines(ChatArchiveFrame.Blacklist)[1]
    has(row, "11-21 林风 远行：|r又跟林风借了 5 金；")
    has(row, "11-20 白鹭 晚晴：|r跟白鹭借了 3 金")
    has(row, "|cff808080（2026-11-20 由 白鹭 晚晴 加入，最后修改 2026-11-21）|r", "when the player was added and last changed")
    W.Run(ChatArchiveFrame.Blacklist.Tabs.black, "OnClick")
    has(listLines(ChatArchiveFrame.Blacklist)[1], "未填写原因 |cff808080（2026-11-21 由 林风 远行 加入）|r")
end)

test("right-clicking a name in the archive opens the menu with that line's GUID, so lists know who it was", function()
    fresh()
    W.Chat("SAY", "我先说的", "马姆达尼 背叛者", { guid = "Player-ROGUE-50" })
    local line = search("")[1]
    local link, text = line:match("|H(player:[^|]+)|h(.-)|h")
    eq(link, "player:马姆达尼 背叛者:0:0:Player-ROGUE-50")

    W.Run(ChatArchiveFrame.Results, "OnHyperlinkClick", link, text, "LeftButton")
    eq(W.itemRefCalls[#W.itemRefCalls].link, link, "a left click still whispers through Blizzard")

    W.Run(ChatArchiveFrame.Results, "OnHyperlinkClick", link, text, "RightButton")
    local opened = W.dropdowns[#W.dropdowns]
    eq(opened.name, "马姆达尼 背叛者")
    eq(opened.guid, "Player-ROGUE-50")
    eq(opened.chatFrame, DEFAULT_CHAT_FRAME)

    menuItem(W.UnitMenu("MENU_UNIT_FRIEND", { name = opened.name, guid = opened.guid }), "记一件事").choose()
    eq(ChatArchiveNoteDialog.Warning:GetText(), "", "no by-name warning")
    fillDialog("在档案里右键记的")
    eq(W.ChatName("CHAT_MSG_SAY", "改名", "改名 了", "Player-ROGUE-50"), "改名 " .. NOTE .. "|cff66bbff（原名 马姆达尼 背叛者）|r")
    eq(W.ChatName("CHAT_MSG_SAY", "马姆达尼", "马姆达尼 背叛者", "Player-ROGUE-51"), "马姆达尼", "not whoever takes the name")

    W.Chat("SAY", "改名后又说", "改名 了", { guid = "Player-ROGUE-50" })
    local renamed = search("")[2]
    local renamedLink = renamed:match("|H(player:[^|]+)|h")
    W.Run(ChatArchiveFrame.Results, "OnHyperlinkEnter", renamedLink)
    eq(GameTooltip.lines[3], "当初记录时的名字：马姆达尼 背叛者", "archive hovers know the GUID too")
end)

test("a line recorded before GUIDs were kept still opens Blizzard's menu by name", function()
    fresh()
    W.Chat("SAY", "很早以前", "老 记录")
    for _, row in ipairs(ChatArchiveDB.rows) do row[9] = 0 end
    local line = search("")[1]
    local link, text = line:match("|H(player:[^|]+)|h(.-)|h")
    eq(link, "player:老 记录")
    local before = #W.dropdowns
    W.Run(ChatArchiveFrame.Results, "OnHyperlinkClick", link, text, "RightButton")
    eq(#W.dropdowns, before)
    eq(W.itemRefCalls[#W.itemRefCalls].button, "RightButton")
end)

test("a player on all three lists shows all three marks", function()
    fresh()
    W.lineGUIDs[5] = "Player-ROGUE-5"
    blacklist("三合一 的人", "骗过", 5)
    noteGood("三合一 的人", "帮过", 5)
    note("三合一 的人", "又借过钱", 5)
    eq(W.ChatName("CHAT_MSG_SAY", "三合一", "三合一 的人", "Player-ROGUE-5"),
        "三合一 |TInterface\\AddOns\\ChatArchive\\Media\\Black:0|t |TInterface\\AddOns\\ChatArchive\\Media\\Good:0|t " .. NOTE)
end)

test("secret unit names under restrictions cause no errors and no false warnings", function()
    fresh()
    W.lineGUIDs[4] = "Player-ROGUE-4"
    blacklist("骗子 张三", "", 4)
    W.party.party1 = { name = W.Secret(), surname = W.Secret(), guid = "Player-ROGUE-9", level = W.Secret() }
    W.units.mouseover = { name = W.Secret(), surname = W.Secret(), guid = W.Secret(), level = 30 }
    W.Fire("GROUP_ROSTER_UPDATE")
    W.Fire("UPDATE_MOUSEOVER_UNIT")
    eq(#W.Warnings(), 0)
    eq(#W.UnitMenu("MENU_UNIT_PARTY", { unit = "party1", name = W.Secret(), surname = W.Secret() }), 0)
    local panel = openBlacklist()
    eq(panel:IsShown(), true, "the lists page opens while grouped with hidden names")
end)

test("the string table keeps only what the archive still refers to", function()
    local ns = fresh()
    ns.Store.Settings().maxRows = 2
    W.Chat("SAY", "一", "早走的人 甲", { guid = "Player-MAGE-1" })
    W.Chat("SAY", "二", "留下的人 乙", { guid = "Player-MAGE-2" })
    W.Chat("SAY", "三", "留下的人 丙", { guid = "Player-MAGE-3" })
    W.Reload()
    local saved = table.concat(ChatArchiveDB.strings, "|")
    if saved:find("早走的人", 1, true) or saved:find("Player-MAGE-1", 1, true) then error("kept: " .. saved) end
    local lines = search("")
    eq(#lines, 2)
    has(lines[1], "|Hplayer:留下的人 乙:0:0:Player-MAGE-2|h")
    has(lines[2], "|Hplayer:留下的人 丙:0:0:Player-MAGE-3|h")
end)

test("a player can be on both lists", function()
    fresh()
    W.lineGUIDs[2] = "Player-ROGUE-2"
    blacklist("复杂 的人", "骗过我", 2)
    noteGood("复杂 的人", "后来又帮过我", 2)
    eq(W.ChatName("CHAT_MSG_SAY", "复杂", "复杂 的人", "Player-ROGUE-2"), "复杂 |TInterface\\AddOns\\ChatArchive\\Media\\Black:0|t |TInterface\\AddOns\\ChatArchive\\Media\\Good:0|t")
end)

test("a blacklist saved before notes existed keeps its reason", function()
    fresh()
    local saved = ChatArchiveDB
    saved.lists = nil
    saved.blacklist = { ["旧 骗子"] = { reason = "老账", at = W.now, by = "林风 远行" } }
    W.Login(saved)
    eq(W.ChatName("CHAT_MSG_SAY", "旧", "旧 骗子", nil), "旧 |TInterface\\AddOns\\ChatArchive\\Media\\Black:0|t")
    W.Run(ChatFrame1, "OnHyperlinkEnter", "player:旧 骗子")
    eq(GameTooltip.lines[3], "老账")
end)

test("links that open Blizzard windows are handed back to the chat frame instead of being followed", function()
    fresh()
    W.Chat("GUILD", "来加入社区 |cffffd100|HclubTicket:ABCDEF|h[加入：某社区]|h|r", "萨尔")
    search("")
    local before = #W.itemRefCalls
    W.Run(ChatArchiveFrame.Results, "OnHyperlinkClick", "clubTicket:ABCDEF", "|HclubTicket:ABCDEF|h[加入：某社区]|h", "LeftButton")
    eq(#W.itemRefCalls, before, "not followed from addon code")
    local shown = DEFAULT_CHAT_FRAME.messages[#DEFAULT_CHAT_FRAME.messages].text
    has(shown, "只能在聊天框里点击")
    has(shown, "|HclubTicket:ABCDEF|h[加入：某社区]|h")
    W.Run(ChatArchiveFrame.Results, "OnHyperlinkClick", "player:萨尔", "[萨尔]", "LeftButton")
    eq(#W.itemRefCalls, before + 1, "safe links still work")
end)

-- Shared history ----------------------------------------------------------------------------------

local function as(name, clubId)
    W.player = name
    if clubId then
        W.NewGuild()
        W.club.id = clubId
    else
        W.club = nil
    end
    return W.Reload()
end

local TRADE = { channelName = "2. 交易 - 暴风城", channelBaseName = "交易 - 暴风城", zoneChannelID = 2 }
local WORLD = { channelName = "6. 大脚世界频道 42", channelBaseName = "大脚世界频道 42" }

test("characters in the same guild see each other's guild and officer chat, stored once", function()
    fresh()
    as("白鹭 晚晴", 1001)
    W.Chat("GUILD", "白鹭在线时的公会聊天", "萨尔")
    W.Chat("OFFICER", "官员频道", "萨尔")
    W.Chat("SAY", "白鹭身边的说", "路人")
    W.Chat("PARTY", "白鹭的小队", "队友")
    W.Chat("WHISPER", "密白鹭", "朋友")
    as("林风 远行", 1001)
    W.Chat("GUILD", "林风在线时的公会聊天", "萨尔")
    local lines = search("")
    eq(#lines, 3, table.concat(lines, "\n"))
    has(lines[1], "白鹭在线时的公会聊天")
    has(lines[2], "官员频道")
    has(lines[3], "林风在线时的公会聊天")
    eq(#ChatArchiveDB.rows, 6, "nothing stored twice")

    W.Choose(ChatArchiveFrame.Characters, "白鹭 晚晴")
    lines = W.Lines()
    eq(#lines, 6, "her own say, party and whisper, and both characters' guild chat")
end)

test("a character can be deleted: what it alone saw goes, shared lines stay for the others, and it can come back", function()
    fresh()
    as("测试 小号", 1001)
    W.Chat("GUILD", "小号在线时的公会聊天", "萨尔")
    W.Chat("SAY", "小号身边的说", "路人")
    W.Chat("WHISPER", "密小号", "朋友")
    as("林风 远行", 1001)
    W.Chat("GUILD", "大号的公会聊天", "萨尔")
    search("")
    local menu = W.Menu(ChatArchiveFrame.Characters)
    eq(menu[1].text, "林风 远行")
    eq(menu[1].initializer, nil, "the logged-in character takes no right-click")
    eq(menu[2].text, "测试 小号")
    local button = { clicks = nil }
    function button:RegisterForClicks(...) self.clicks = table.concat({ ... }, " ") end
    menu[2].initializer(button)
    eq(button.clicks, "LeftButtonUp RightButtonUp", "the entry takes right-clicks while it shows")
    menu[2].resetter(button)
    eq(button.clicks, "LeftButtonUp", "and gives the shared button back as it was")
    GameTooltip.lines = {}
    menu[2].tooltip(GameTooltip)
    eq(GameTooltip.lines[1], "右键可打开菜单，例如删除这个角色。")
    W.Choose(ChatArchiveFrame.Characters, "测试 小号")
    menu = W.Menu(ChatArchiveFrame.Characters)
    eq(menu[1].submenuDeactivated, nil, "the logged-in character has no actions")
    eq(menu[2].submenuDeactivated, true, "its actions open on a right-click only, not on hover or a left click")
    eq(menu[2].choose({ buttonName = "RightButton" }), MenuResponse.Open, "the character menu stays open")
    eq(menu[2].submenuOpened, true, "beside it, its actions")
    eq(W.popup, nil, "a right-click asks nothing yet")
    local actions = menu[2].children
    eq(#actions, 1)
    eq(actions[1].text, "删除这个角色")
    actions[1].choose()
    eq(W.popup, "CHATARCHIVE_FORGET")
    local popup = W.popups[#W.popups]
    eq(popup.arg1, "测试 小号")
    eq(#W.Lines(), 4, "nothing deleted before it is confirmed")
    StaticPopupDialogs.CHATARCHIVE_FORGET.OnAccept(nil, popup.data)

    menu = W.Menu(ChatArchiveFrame.Characters)
    eq(#menu, 1, "gone from the list")
    eq(menu[1].text, "林风 远行")
    eq(menu[1].selected, true, "back on the logged-in character")
    local all = table.concat(W.Lines(), "\n")
    has(all, "小号在线时的公会聊天", "a shared guild line stays")
    has(all, "大号的公会聊天")
    hasNot(table.concat(ChatArchiveDB.strings, "\n"), "小号身边的说")
    hasNot(table.concat(ChatArchiveDB.strings, "\n"), "密小号")
    eq(#ChatArchiveDB.rows, 2)

    W.Reload()
    search("")
    eq(#W.Menu(ChatArchiveFrame.Characters), 1, "still gone after a reload")
    as("测试 小号", 1001)
    W.Chat("SAY", "我又回来了", "路人")
    search("")
    eq(W.Menu(ChatArchiveFrame.Characters)[2].text, "测试 小号", "logging in again adds it back")
end)

test("another guild's chat is not shared", function()
    fresh()
    as("白鹭 晚晴", 1001)
    W.Chat("GUILD", "一号公会", "萨尔")
    as("林风 远行", 2002)
    eq(#search(""), 0)
end)

test("custom channels are shared on the realm; zone channels only in the same zone and faction", function()
    fresh()
    as("白鹭 晚晴")
    W.Chat("CHANNEL", "世界频道里说的", "甲", WORLD)
    W.Chat("CHANNEL", "暴风城交易", "乙", TRADE)
    as("林风 远行")
    eq(#search(""), 0, "not in those channels yet")
    W.Chat("CHANNEL", "林风也进了世界频道", "丙", WORLD)
    local lines = search("")
    eq(#lines, 2)
    has(lines[1], "世界频道里说的")
    W.Chat("CHANNEL", "林风在暴风城交易", "丁", TRADE)
    eq(#search(""), 4)

    W.faction = "Horde"
    as("部落 小号")
    W.Chat("CHANNEL", "部落的交易", "戊", TRADE)
    local horde = search("")
    eq(#horde, 1, "another faction's trade channel is another channel")
end)

test("Battle.net whispers reach every character of the account", function()
    fresh()
    W.friends = { { battleTag = "Friend#1234", accountName = "|Kq7|k", sessionID = 7 } }
    as("白鹭 晚晴")
    W.Chat("BN_WHISPER", "战网找你", "|Kq7|k", { bnSenderID = 7 })
    as("林风 远行")
    local lines = search("")
    eq(#lines, 1)
    has(lines[1], "战网找你")
end)

test("guild lines recorded before scopes were kept join the guild when their character logs in", function()
    fresh()
    as("白鹭 晚晴")
    W.Chat("GUILD", "旧版本记的公会聊天", "萨尔")
    for _, row in ipairs(ChatArchiveDB.rows) do row[8], row[9], row[10] = nil, nil, nil end
    as("白鹭 晚晴", 1001)
    as("林风 远行", 1001)
    has(search("")[1], "旧版本记的公会聊天")
end)

-- Sharing lists ------------------------------------------------------------------------------------

-- Each player of the fake world keeps their own saved variables; `become` logs in as one.
local world = {}

local function become(player)
    if W.current then world[W.current] = ChatArchiveDB end
    W.player, W.current = player, player
    local ns = W.Login(world[player])
    W.FlushTimers()
    return ns
end

local function newWorld()
    fresh()
    world, W.current = {}, nil
end

local function shareRow(label)
    for _, widget in ipairs(ChatArchiveShareFrame.widgets) do
        if widget:IsShown() and widget.label:GetText():find(label, 1, true) then return widget end
    end
    error("no row " .. label)
end

local function tick(label)
    local widget = shareRow(label)
    widget:SetChecked(not widget:GetChecked())
    W.Run(widget, "OnClick")
end

local function sendTo(target)
    ChatArchiveShareFrame.Recipient:SetText(target)
    W.Run(ChatArchiveShareFrame.Send, "OnClick")
    W.FlushTimers()
end

-- The offer window as the receiver sees it: title, summary and the preview's lines.
local function offer()
    local frame = ChatArchiveShareOffer
    eq(frame:IsShown(), true)
    local lines = {}
    for _, m in ipairs(frame.Preview.messages) do lines[#lines + 1] = m.text end
    return { title = frame.title, summary = frame.Summary:GetText(), lines = lines }
end

local function accept()
    W.Run(ChatArchiveShareOffer.Accept, "OnClick")
    W.FlushTimers()
end

local function decline()
    W.Run(ChatArchiveShareOffer.Decline, "OnClick")
    W.FlushTimers()
end

local function offerShown()
    return ChatArchiveShareOffer ~= nil and ChatArchiveShareOffer:IsShown()
end

local function hover(name, lineID)
    GameTooltip.lines = {}
    W.Run(ChatFrame1, "OnHyperlinkEnter", "player:" .. name .. ":" .. lineID .. ":SAY")
    return GameTooltip.lines
end

-- Friends ----------------------------------------------------------------------------------------

local BNET_MARK = "|TInterface\\AddOns\\ChatArchive\\Media\\BNetFriend:0|t"
local FRIEND_MARK = "|TInterface\\AddOns\\ChatArchive\\Media\\Friend:0|t"

local function titlesOf(items)
    local titles, entries = {}, {}
    for _, item in ipairs(items) do
        if item.title then titles[#titles + 1] = item.text else entries[#entries + 1] = item.text end
    end
    return titles, entries
end

local function befriend()
    W.friends = { { sessionID = 7, battleTag = "Owl#1234", accountName = "|Kq7|k", note = "公会的法师",
        character = { name = "托达克 火锻", guid = "Player-HUNTER-21", level = 60, area = "铁炉堡" } } }
    W.friendList = { { name = "老王 隔壁", guid = "Player-WARRIOR-22", level = 40, area = "暴风城", connected = true,
        notes = "以前的队友" } }
    W.lineGUIDs[21], W.lineGUIDs[22], W.lineGUIDs[23] = "Player-HUNTER-21", "Player-WARRIOR-22", "Player-MAGE-23"
end

test("a Battle.net friend's character and an in-game friend each get their mark in chat; others none", function()
    fresh()
    befriend()
    eq(W.ChatName("CHAT_MSG_SAY", "托达克 火锻", "托达克 火锻", "Player-HUNTER-21"), "托达克 火锻 " .. BNET_MARK)
    eq(W.ChatName("CHAT_MSG_GUILD", "老王 隔壁", "老王 隔壁", "Player-WARRIOR-22"), "老王 隔壁 " .. FRIEND_MARK)
    eq(W.ChatName("CHAT_MSG_SAY", "路人 甲", "路人 甲", "Player-MAGE-23"), "路人 甲")
    note("托达克 火锻", "来自火锻氏族", 21)
    eq(W.ChatName("CHAT_MSG_SAY", "托达克 火锻", "托达克 火锻", "Player-HUNTER-21"),
        "托达克 火锻 |TInterface\\AddOns\\ChatArchive\\Media\\Note:0|t " .. BNET_MARK, "after the list marks")
end)

test("a Battle.net friend's characters stay known when they are offline or on another one, and after a reload", function()
    fresh()
    befriend()
    eq(W.ChatName("CHAT_MSG_SAY", "托达克 火锻", "托达克 火锻", "Player-HUNTER-21"), "托达克 火锻 " .. BNET_MARK)
    W.friends[1].character = nil
    W.Fire("BN_FRIEND_INFO_CHANGED", 1)
    W.Reload()
    eq(W.ChatName("CHAT_MSG_SAY", "托达克 火锻", "托达克 火锻", "Player-HUNTER-21"), "托达克 火锻 " .. BNET_MARK, "offline")
    local lines = hover("托达克 火锻", 21)
    eq(lines[2], "战网好友：Owl")
    eq(lines[3], "备注：公会的法师", "no level or zone while offline")

    W.friends[1].character = { name = "小号 火锻", guid = "Player-MAGE-24", level = 20, area = "暴风城" }
    W.Fire("BN_FRIEND_INFO_CHANGED", 1)
    lines = hover("托达克 火锻", 21)
    eq(lines[3], "正在玩 小号 火锻", "the character they are on now")
    eq(lines[4], "备注：公会的法师", "not that character's level and zone as this one's")
    W.lineGUIDs[24] = "Player-MAGE-24"
    lines = hover("小号 火锻", 24)
    eq(lines[3], "20 级，暴风城")

    W.friends = {}
    W.Fire("BN_FRIEND_LIST_SIZE_CHANGED")
    eq(W.ChatName("CHAT_MSG_SAY", "托达克 火锻", "托达克 火锻", "Player-HUNTER-21"), "托达克 火锻", "no longer a friend")
end)

test("hovering a friend's name says who they are: the Battle.net account or friend, the note, level and zone", function()
    fresh()
    befriend()
    local lines = hover("托达克 火锻", 21)
    eq(lines[1], "托达克 火锻 猎人", "with the class the client knows")
    eq(lines[2], "战网好友：Owl")
    eq(lines[3], "60 级，铁炉堡")
    eq(lines[4], "备注：公会的法师")
    lines = hover("老王 隔壁", 22)
    eq(lines[1], "老王 隔壁 |cffc69b6d战士|r")
    eq(lines[2], "游戏好友")
    eq(lines[3], "40 级，暴风城")
    eq(lines[4], "备注：以前的队友")
    GameTooltip.lines = {}
    eq(#hover("路人 甲", 23), 0, "strangers' links leave the tooltip alone")
end)

test("a friend's right-click menu says who they are, where Daylight UI's chat gives no hover", function()
    fresh()
    befriend()
    local titles = {}
    for _, item in ipairs(W.UnitMenu("MENU_UNIT_FRIEND", { name = "托达克 火锻", lineID = 21 })) do
        if item.title then titles[#titles + 1] = item.text end
    end
    eq(titles[1], "|cff82c5ff战网好友：Owl|r", "in the friends list's colour for Battle.net names")
    eq(titles[2], "60 级，铁炉堡")
    eq(titles[3], "备注：公会的法师")
    titles = {}
    for _, item in ipairs(W.UnitMenu("MENU_UNIT_FRIEND", { name = "老王 隔壁", lineID = 22 })) do
        if item.title then titles[#titles + 1] = item.text end
    end
    eq(titles[1], "|cfffee15c游戏好友|r")
    eq(titles[3], "备注：以前的队友")
    for _, item in ipairs(W.UnitMenu("MENU_UNIT_FRIEND", { name = "路人 甲", lineID = 23 })) do
        eq(item.title, nil, "nothing for strangers")
    end
end)

test("friend info and the lists in the guild and community windows' menus, and in a chat menu with no line to ask", function()
    fresh()
    befriend()
    local titles, entries = titlesOf(W.UnitMenu("MENU_UNIT_COMMUNITIES_GUILD_MEMBER",
        { name = "老王 隔壁", guid = "Player-WARRIOR-22", clubMemberInfo = { presence = Enum.ClubMemberPresence.Online } }))
    eq(titles[1], "|cfffee15c游戏好友|r", "the guild roster")
    eq(entries[1], "记一件好事")
    titles = titlesOf(W.UnitMenu("MENU_UNIT_COMMUNITIES_WOW_MEMBER",
        { name = "托达克 火锻", guid = "Player-HUNTER-21", clubMemberInfo = { presence = Enum.ClubMemberPresence.Online } }))
    eq(titles[1], "|cff82c5ff战网好友：Owl|r", "a community's member list")
    -- The chat's own menu when the client no longer answers for the line: the GUID that last spoke as that name.
    W.ChatName("CHAT_MSG_SAY", "托达克 火锻", "托达克 火锻", "Player-HUNTER-21")
    titles = titlesOf(W.UnitMenu("MENU_UNIT_FRIEND", { name = "托达克 火锻", lineID = "999" }))
    eq(titles[1], "|cff82c5ff战网好友：Owl|r")
    local _, offline = titlesOf(W.UnitMenu("MENU_UNIT_COMMUNITIES_GUILD_MEMBER",
        { name = "老王 隔壁", guid = "Player-WARRIOR-22", clubMemberInfo = { presence = Enum.ClubMemberPresence.Offline } }))
    for _, text in ipairs(offline) do
        if text == "把名单分享给对方" then error("no sharing with someone offline") end
    end
end)

test("a Battle.net whisper shows the friend's Battle.net note, in chat and in the archive", function()
    fresh()
    befriend()
    eq(W.ChatName("CHAT_MSG_BN_WHISPER", "|Kq7|k", "|Kq7|k", nil, 31, 7), "|Kq7|k（托达克 火锻，公会的法师）",
        "in chat: the character they are on, then the note")
    eq(W.ChatName("CHAT_MSG_BN_WHISPER_INFORM", "|Kq7|k", "|Kq7|k", nil, 32, 7), "|Kq7|k（托达克 火锻，公会的法师）")
    W.Chat("BN_WHISPER", "在吗", "|Kq7|k", { bnSenderID = 7 })
    has(search("")[1], "|h[Owl（托达克 火锻，公会的法师）]|h悄悄地说：在吗", "the archive: the character then, and the note")
    W.friends[1].note = ""
    eq(W.ChatName("CHAT_MSG_BN_WHISPER", "|Kq7|k", "|Kq7|k", nil, 33, 7), "|Kq7|k（托达克 火锻）")
    W.friends[1].character = nil
    eq(W.ChatName("CHAT_MSG_BN_WHISPER", "|Kq7|k", "|Kq7|k", nil, 34, 7), "|Kq7|k", "out of WoW and no note: as it was")
    W.friends[1].character = { name = "托达克 火锻", guid = "Player-HUNTER-21", level = 60, area = "铁炉堡" }

    W.friends[1].note = "公会的法师"
    GameTooltip.lines = {}
    W.Run(ChatArchiveFrame.Results, "OnHyperlinkEnter", "BNplayer:|Kq7|k:7:0:BN_WHISPER:0")
    eq(GameTooltip.lines[1], "战网好友：Owl")
    eq(GameTooltip.lines[2], "正在玩 托达克 火锻")
    eq(GameTooltip.lines[3], "60 级，铁炉堡")
    eq(GameTooltip.lines[4], "备注：公会的法师")
end)

test("an archived Battle.net whisper keeps the character the friend was on then, through a reload", function()
    fresh()
    befriend()
    W.Chat("BN_WHISPER", "在吗", "|Kq7|k", { bnSenderID = 7 })
    W.Chat("BN_WHISPER_INFORM", "在的", "|Kq7|k", { bnSenderID = 7 })
    W.friends[1].character = nil
    W.Chat("BN_WHISPER", "下线了", "|Kq7|k", { bnSenderID = 7 })
    W.friends[1].character = { name = "吉安娜", guid = "Player-MAGE-24", level = 70, area = "达拉然" }
    W.Reload()
    local lines = search("")
    has(lines[1], "|h[Owl（托达克 火锻，公会的法师）]|h悄悄地说：在吗", "not the character they are on now")
    has(lines[2], "发送给|HBNplayer:|Kq7|k:7:0:BN_WHISPER:0|h[Owl（托达克 火锻，公会的法师）]|h：在的",
        "a whisper sent: the character of the friend whispered to")
    has(lines[3], "|h[Owl（公会的法师）]|h悄悄地说：下线了", "out of WoW then: the note alone")
    W.friends = {}
    W.Reload()
    has(search("")[1], "[Owl（托达克 火锻）]悄悄地说：在吗", "no longer a friend: the BattleTag's name and the character")
end)

test("a friend in this game only is a friend with the friend mark, level, zone and note; a record off the friends list is none", function()
    fresh()
    befriend()
    W.bnetStrangers = { ["Player-PRIEST-30"] = { name = "多娜 斯莱特林", level = 60, area = "灼热峡谷", note = "一起打过黑上", title = true },
        ["Player-MAGE-31"] = { name = "路人 甲" } }
    W.lineGUIDs[30], W.lineGUIDs[31] = "Player-PRIEST-30", "Player-MAGE-31"
    eq(W.ChatName("CHAT_MSG_WHISPER", "多娜 斯莱特林", "多娜 斯莱特林", "Player-PRIEST-30", 30), "多娜 斯莱特林 " .. FRIEND_MARK)
    local titles = titlesOf(W.UnitMenu("MENU_UNIT_FRIEND", { name = "多娜 斯莱特林", lineID = 30 }))
    eq(table.concat(titles, " / "), "|cfffee15c游戏好友|r / 60 级，灼热峡谷 / 备注：一起打过黑上",
        "not 战网好友 with the character's name")
    eq(hover("多娜 斯莱特林", 30)[2], "游戏好友")
    eq(W.ChatName("CHAT_MSG_WHISPER", "路人 甲", "路人 甲", "Player-MAGE-31", 31), "路人 甲")
    eq(#titlesOf(W.UnitMenu("MENU_UNIT_FRIEND", { name = "路人 甲", lineID = 31 })), 0)
    titles = titlesOf(W.UnitMenu("MENU_UNIT_FRIEND", { name = "托达克 火锻", lineID = 21 }))
    eq(titles[1], "|cff82c5ff战网好友：Owl|r", "a Battle.net friend's menu names their BattleTag, not the name the client gives the account")
end)

test("a friend in this game only whose record by character says neither kind nor BattleTag is told by the friends list's", function()
    fresh()
    befriend()
    W.friends[1].title, W.friends[1].taglessByGUID = true, true
    eq(W.ChatName("CHAT_MSG_WHISPER", "托达克 火锻", "托达克 火锻", "Player-HUNTER-21", 21), "托达克 火锻 " .. FRIEND_MARK)
    local titles = titlesOf(W.UnitMenu("MENU_UNIT_FRIEND", { name = "托达克 火锻", lineID = 21 }))
    eq(table.concat(titles, " / "), "|cfffee15c游戏好友|r / 60 级，铁炉堡 / 备注：公会的法师", "not 战网好友 with a BattleTag the list never shows")
    W.friends[1].character.guid = "Player-HUNTER-99"
    eq(W.ChatName("CHAT_MSG_SAY", "托达克 火锻", "托达克 火锻", "Player-HUNTER-21", 22), "托达克 火锻 " .. FRIEND_MARK,
        "still a friend in this game once on another character")
end)

test("a friend whose character the client reports without a BattleTag is still a friend, named by the account's", function()
    fresh()
    befriend()
    W.friends[1].taglessByGUID = true
    eq(W.ChatName("CHAT_MSG_WHISPER", "托达克 火锻", "托达克 火锻", "Player-HUNTER-21", 21), "托达克 火锻 " .. BNET_MARK)
    local titles = titlesOf(W.UnitMenu("MENU_UNIT_FRIEND", { name = "托达克 火锻", lineID = 21 }))
    eq(titles[1], "|cff82c5ff战网好友：Owl|r", "the BattleTag from the account's own record, not the character's name")
    eq(titles[#titles], "备注：公会的法师")
    W.friends[1].character.guid = "Player-HUNTER-99"
    eq(W.ChatName("CHAT_MSG_SAY", "托达克 火锻", "托达克 火锻", "Player-HUNTER-21", 22), "托达克 火锻 " .. BNET_MARK,
        "remembered under the BattleTag once on another character")
end)

test("a Battle.net name's menu says which character the friend is on, and nothing when there is nothing to say", function()
    fresh()
    befriend()
    local items = W.UnitMenu("MENU_UNIT_BN_FRIEND", { name = "|Kq7|k", bnetIDAccount = 7 })
    local titles, entries = titlesOf(items)
    eq(table.concat(titles, " / "), "正在玩 托达克 火锻 / 60 级，铁炉堡 / 备注：公会的法师")
    eq(#entries, 0, "no list entries: the lists are kept by character")
    W.friends[1].character = nil
    titles = titlesOf(W.UnitMenu("MENU_UNIT_BN_FRIEND_OFFLINE", { name = "|Kq7|k", bnetIDAccount = 7 }))
    eq(table.concat(titles, " / "), "备注：公会的法师", "out of WoW: no character, level or zone")
    W.friends[1].note = ""
    items = W.UnitMenu("MENU_UNIT_BN_FRIEND_OFFLINE", { name = "|Kq7|k", bnetIDAccount = 7 })
    eq(#items, 0)
    eq(items.dividers, nil, "not even a divider")
end)

test("the archive marks friends' lines too", function()
    fresh()
    befriend()
    W.Chat("SAY", "我来自火锻氏族", "托达克 火锻", { lineID = 21, guid = "Player-HUNTER-21" })
    W.Chat("SAY", "隔壁的", "老王 隔壁", { lineID = 22, guid = "Player-WARRIOR-22" })
    local lines = search("")
    has(lines[1], BNET_MARK)
    has(lines[2], FRIEND_MARK)
end)

test("with Daylight UI, a share offer wears its look, and its preview the chat's font", function()
    newWorld()
    W.daylight = true
    W.lineGUIDs[61] = "Player-4373-0000003D"
    become("甲 一")
    note("骗子 张三", "甲写的", 61)
    W.Slash("share")
    eq(W.skinned.controls[shareRow("骗子 张三")], true, "the share window's rows")
    W.lineGUIDs[62] = "Player-4373-0000003E"
    note("路过 李四", "新记的", 62)
    eq(ChatArchiveShareFrame:IsShown(), true)
    eq(W.skinned.controls[shareRow("新记的")], true, "and rows added while it is open")
    tick("骗子 张三")
    sendTo("乙 二")
    become("乙 二")
    W.Deliver()
    eq(offer().lines[1], "[记事] 骗子 张三：甲写的")
    eq(W.skinned.window[ChatArchiveShareOffer], true)
    eq(ChatArchiveShareOffer.Preview.fontFile, (DEFAULT_CHAT_FRAME:GetFont()))
end)

test("a note passed from A to B and on to C is credited to who sent it, with the day it came; nothing comes back twice", function()
    newWorld()
    W.lineGUIDs[61] = "Player-4373-0000003D"
    become("甲 一")
    note("骗子 张三", "甲写的", 61)
    W.Slash("share")
    tick("骗子 张三")
    sendTo("乙 二")
    eq(ChatArchiveShareFrame:IsShown(), false)
    has(W.prints[#W.prints], "名单已发给 乙 二")
    eq(W.addonOut[1].prefix, "ChatArchive")
    eq(W.addonOut[1].chatType, "WHISPER")

    become("乙 二")
    W.Deliver()
    eq(offer().title, "甲 一 想分享名单给你")
    eq(offer().summary, "记事 1 人（1 条）")
    eq(offer().lines[1], "[记事] 骗子 张三：甲写的", "the receiver reads what comes before saying yes")
    accept()
    has(W.prints[#W.prints], "已合并 甲 一 分享的名单：新增 1 人、1 条记录")
    local lines = hover("骗子 张三", 61)
    eq(lines[3], "甲写的")
    eq(lines[4], "2026-11-20 由 甲 一 分享")

    W.now = W.now + 86400
    note("骗子 张三", "乙写的", 61)
    W.Slash("share")
    tick("骗子 张三")
    sendTo("丙 三")

    become("丙 三")
    W.Deliver()
    eq(offer().summary, "记事 1 人（2 条）")
    accept()
    lines = hover("骗子 张三", 61)
    eq(lines[2], "记事")
    eq(lines[3], "乙写的")
    eq(lines[4], "2026-11-21 由 乙 二 分享")
    eq(lines[5], "甲写的")
    eq(lines[6], "2026-11-21 由 乙 二 分享", "who wrote it first does not travel")
    eq(W.ChatName("CHAT_MSG_SAY", "骗子", "骗子 张三", "Player-4373-0000003D"), "骗子 " .. NOTE, "the GUID came along")

    W.Slash("share")
    tick("骗子 张三")
    sendTo("甲 一")
    become("甲 一")
    W.Deliver()
    accept()
    has(W.prints[#W.prints], "新增 0 人、1 条记录", "only 乙's note is new to 甲")
    lines = hover("骗子 张三", 61)
    eq(lines[3], "乙写的")
    eq(lines[4], "2026-11-21 由 丙 三 分享")
    eq(lines[5], "甲写的")
    eq(lines[6], "2026-11-20 由 甲 一 记录", "甲's own note stays 甲's")
    eq(lines[7], nil)
    W.Slash("note")
    hasNot(listLines(ChatArchiveFrame.Blacklist)[1], "最后修改", "a note someone shares is not 甲's own change")
end)

test("the share window sends just the ticked notes, or whole lists from a header", function()
    newWorld()
    W.lineGUIDs[62] = "Player-4373-0000003E"
    become("甲 一")
    note("话多 的人", "第一条", 62)
    W.now = W.now + 60
    note("话多 的人", "第二条", 62)
    blacklist("坏蛋 甲", "骗金", 63)
    blacklist("坏蛋 乙", "骗装备", 64)
    W.Slash("share")
    tick("第一条")
    tick("黑名单（2 人）")
    sendTo("乙 二")
    become("乙 二")
    W.Deliver()
    eq(offer().summary, "记事 1 人（1 条），黑名单 2 人（2 条）")
    accept()
    W.Slash("note")
    local row = listLines(ChatArchiveFrame.Blacklist)[1]
    has(row, "第一条")
    hasNot(row, "第二条")
end)

test("declining, an accepted answer and silence each tell the sender", function()
    newWorld()
    become("甲 一")
    note("某 人", "x", 71)
    W.Slash("share")
    tick("某 人")
    sendTo("乙 二")
    local id = W.addonOut[1].message:match("^S:(%x+):")
    W.Fire("CHAT_MSG_ADDON", "ChatArchive", "R:" .. id .. ":1", "WHISPER", "乙 二", "甲 一", 0, 0, "", 0)
    has(W.prints[#W.prints], "乙 二 接受了你分享的名单")
    W.FlushTimers(true)
    hasNot(W.prints[#W.prints], "没有回应", "answered: no timeout message")

    W.Slash("share")
    tick("某 人")
    sendTo("丙 三")
    W.FlushTimers(true)
    has(W.prints[#W.prints], "丙 三 没有回应")

    become("乙 二")
    W.Deliver()
    decline()
    has(W.addonOut[#W.addonOut].message, ":0", "a no goes back")
    eq(ChatArchiveDB.lists.note["某 人"], nil, "nothing merged")
    eq(offerShown(), false)
end)

test("throttled sends are retried; a refused one is reported and the rest dropped", function()
    newWorld()
    become("甲 一")
    note("某 人", string.rep("很长的记录", 30), 72)
    W.sendResults = { 3, 0 }
    W.Slash("share")
    tick("某 人")
    sendTo("乙 二")
    local parts = #W.addonOut
    if parts < 2 then error("expected several parts, got " .. parts) end
    has(W.prints[#W.prints], "名单已发给 乙 二")
    become("乙 二")
    W.Deliver()
    accept()
    W.Slash("note")
    has(listLines(ChatArchiveFrame.Blacklist)[1], "很长的记录很长的记录")

    become("甲 一")
    W.addonOut = {}
    W.sendResults = { 11 }
    W.Slash("share")
    tick("某 人")
    sendTo("乙 二")
    has(W.prints[#W.prints], "无法发给 乙 二：此处聊天受限")
    eq(#W.addonOut, 0)
end)

test("shared data is checked: control codes stripped, bad names, GUIDs, kinds and sizes dropped", function()
    newWorld()
    become("乙 二")
    local payload = { v = 1, entries = {
        { k = "note", n = "坏 人", g = "not-a-guid", a = W.now, b = "坏:人", notes = {
            { t = "点我 |Haddon:ChatArchive:unlist:black:好人|h[移出]|h |cffff0000红|r", a = W.now, b = "攻:击者" },
            { t = string.rep("长", 600), a = W.now, b = "x" },
            { t = "   ", b = "x" },
        } },
        { k = "evil", n = "某 人", notes = {} },
        { k = "black", n = "冒:号", notes = {} },
    } }
    local data = C_EncodingUtil.EncodeBase64(C_EncodingUtil.CompressString(C_EncodingUtil.SerializeCBOR(payload)))
    W.Fire("CHAT_MSG_ADDON", "ChatArchive", "S:abc1:1:1:" .. data, "WHISPER", "攻击者 甲", "乙 二", 0, 0, "", 0)
    W.FlushTimers()
    eq(offer().summary, "记事 1 人（1 条）")
    accept()
    local entry = ChatArchiveDB.lists.note["坏 人"]
    eq(entry.guid, nil)
    eq(#entry.notes, 1)
    eq(entry.notes[1].text, "点我 [移出] 红")
    eq(entry.notes[1].by, nil)
    eq(ChatArchiveDB.lists.black["冒:号"], nil)

    W.Fire("CHAT_MSG_ADDON", "ChatArchive", "S:abc2:1:1:zz", "WHISPER", "攻击者 甲", "乙 二", 0, 0, "", 0)
    W.FlushTimers()
    has(W.prints[#W.prints], "攻击者 甲 发来的名单无法读取")
end)

test("one share per sender at a time (the next is answered busy), none from a blacklisted player", function()
    newWorld()
    become("甲 一")
    note("某 人", "x", 73)
    W.Slash("share")
    tick("某 人")
    sendTo("乙 二")
    W.Slash("share")
    tick("某 人")
    sendTo("乙 二")
    become("乙 二")
    W.Deliver()
    eq(offerShown(), true)
    local answers = {}
    for _, m in ipairs(W.addonOut) do answers[#answers + 1] = m.message end
    has(table.concat(answers, " "), ":2", "the second share is answered busy")
    accept()

    blacklist("甲 一", "骚扰", 74)
    become("甲 一")
    W.Slash("share")
    tick("某 人")
    sendTo("乙 二")
    become("乙 二")
    W.addonOut = {}
    W.Deliver()
    eq(offerShown(), false, "a blacklisted sender is ignored")
    eq(#W.addonOut, 0, "and not answered")
end)

test("a shared player whose name here belongs to another GUID is left out", function()
    newWorld()
    W.lineGUIDs[81] = "Player-4373-00000051"
    W.lineGUIDs[82] = "Player-4373-00000052"
    become("乙 二")
    note("撞名 的人", "乙认识的那个", 81)
    become("甲 一")
    note("撞名 的人", "甲认识的那个", 82)
    W.Slash("share")
    tick("撞名 的人")
    sendTo("乙 二")
    become("乙 二")
    W.Deliver()
    accept()
    local entry = ChatArchiveDB.lists.note["撞名 的人"]
    eq(#entry.notes, 1)
    eq(entry.notes[1].text, "乙认识的那个")
end)

-- Shares as another client could craft them.
local function craft(sender, id, payload)
    local data = C_EncodingUtil.EncodeBase64(C_EncodingUtil.CompressString(C_EncodingUtil.SerializeCBOR(payload)))
    W.Fire("CHAT_MSG_ADDON", "ChatArchive", "S:" .. id .. ":1:1:" .. data, "WHISPER", sender, W.CurrentName(), 0, 0, "", 0)
    W.FlushTimers()
end

test("a change to a shared note is shown as one's own; passed on, the note is the sender's, unchanged", function()
    newWorld()
    W.lineGUIDs[61] = "Player-4373-0000003D"
    become("甲 一")
    note("骗子 张三", "甲写的", 61)
    W.Slash("share")
    tick("骗子 张三")
    sendTo("乙 二")
    become("乙 二")
    W.Deliver()
    accept()
    W.now = W.now + 86400
    menuItem(W.UnitMenu("MENU_UNIT_FRIEND", { name = "骗子 张三", lineID = 61 }), "编辑记事").choose()
    fillDialog("乙改过的")
    eq(hover("骗子 张三", 61)[4], "2026-11-20 由 甲 一 分享，2026-11-21 由 乙 二 修改")
    W.Slash("share")
    tick("骗子 张三")
    sendTo("丙 三")
    become("丙 三")
    W.Deliver()
    accept()
    local lines = hover("骗子 张三", 61)
    eq(lines[3], "乙改过的")
    eq(lines[4], "2026-11-21 由 乙 二 分享", "the sender's change is not this player's change")
end)

test("a share brings only text: writers, dates and changes in it are not taken, even one naming the receiver", function()
    newWorld()
    become("乙 二")
    craft("甲 一", "b1", { entries = { { k = "note", n = "某 人", a = W.now - 864000, b = "乙 二", notes = {
        { t = "改过", a = W.now - 864000, b = "乙 二", e = W.now - 86400, eb = "乙 二" },
    } } } })
    accept()
    W.Slash("note")
    local row = listLines(ChatArchiveFrame.Blacklist)[1]
    has(row, "|cff80808011-20 甲 一 分享：|r改过")
    has(row, "（2026-11-20 由 甲 一 分享，")
    hasNot(row, "改：")
    hasNot(row, "乙 二")
end)

test("a huge field in a share is refused at once, before any pattern runs on it", function()
    newWorld()
    become("乙 二")
    local started = os.clock()
    craft("攻击者 甲", "a1", { entries = { { k = "note", n = "某 人", notes = { { t = string.rep("|H", 100000), a = W.now } } } } })
    if os.clock() - started > 0.5 then error("took " .. (os.clock() - started) .. "s") end
    eq(offer().summary, "记事 1 人（0 条）", "the player came through, the oversized note did not")
end)

test("what the sender may send, the receiver keeps: long notes in characters, many notes", function()
    newWorld()
    W.lineGUIDs[91] = "Player-4373-0000005B"
    become("甲 一")
    note("话痨 某", string.rep("长", 200), 91)
    for i = 1, 59 do W.now = W.now + 1; note("话痨 某", "第" .. i .. "条", 91) end
    W.Slash("share")
    tick("话痨 某")
    sendTo("乙 二")
    become("乙 二")
    W.Deliver()
    eq(offer().summary, "记事 1 人（60 条）")
    accept()
    eq(#ChatArchiveDB.lists.note["话痨 某"].notes, 60)

    become("甲 一")
    for i = 60, 201 do W.now = W.now + 1; ChatArchiveDB.lists.note["话痨 某"].notes[#ChatArchiveDB.lists.note["话痨 某"].notes + 1] = { text = "n" .. i, at = W.now, by = "甲 一" } end
    W.Slash("share")
    tick("话痨 某")
    sendTo("乙 二")
    has(ChatArchiveShareFrame.Status:GetText(), "话痨 某 的记录超过 200 条")
end)

test("ticks follow the notes themselves: a list changing under the window never sends another note", function()
    newWorld()
    W.lineGUIDs[92] = "Player-4373-0000005C"
    become("丙 三")
    W.now = W.now - 86400
    note("某 人", "更早的一条", 92)
    W.Slash("share")
    tick("某 人")
    sendTo("乙 二")
    W.now = W.now + 86400

    become("乙 二")
    note("某 人", "公开的", 92)
    W.now = W.now + 60
    note("某 人", "秘密的", 92)
    W.Slash("share")
    tick("公开的")
    -- An older note arrives and sorts in front while the window is open.
    W.Deliver()
    accept()
    sendTo("甲 一")
    become("甲 一")
    W.Deliver()
    local lines = offer().lines
    has(lines[1], "公开的")
    hasNot(lines[1], "秘密的")
    hasNot(lines[1], "更早的一条")
end)

test("a ticked note changed while the share window is open is sent as changed", function()
    newWorld()
    W.lineGUIDs[94] = "Player-4373-0000005E"
    become("乙 二")
    note("某 人", "原来写的", 94)
    note("某 人", "不发的", 94)
    W.Slash("share")
    tick("原来写的")
    W.now = W.now + 60
    menuItem(W.UnitMenu("MENU_UNIT_FRIEND", { name = "某 人", lineID = 94 }), "编辑记事").choose()
    fillDialog("不发的\n改过了")
    sendTo("甲 一")
    become("甲 一")
    W.Deliver()
    local lines = offer().lines
    eq(#lines, 1)
    has(lines[1], "改过了")
end)

test("removing a player while the share window is open leaves it working", function()
    newWorld()
    become("甲 一")
    note("要删的 人", "x", 93)
    W.Slash("share")
    shareRow("要删的 人")
    menuItem(W.UnitMenu("MENU_UNIT_FRIEND", { name = "要删的 人" }), "移出记事").choose()
    for _, widget in ipairs(ChatArchiveShareFrame.widgets) do
        if widget:IsShown() and widget.label:GetText():find("要删的", 1, true) then error("row still shown") end
    end
    tick("记事（0 人）")
end)

test("an entry without notes is credited to who sent it, whatever writer it names", function()
    newWorld()
    become("乙 二")
    craft("坏 人", "a2", { entries = { { k = "black", n = "无辜 者", a = W.now, b = "乙 二", notes = {} } } })
    accept()
    W.Run(ChatFrame1, "OnHyperlinkEnter", "player:无辜 者")
    eq(GameTooltip.lines[4], "2026-11-20 由 坏 人 分享")
end)

test("a note whose text changes in transit still comes back once", function()
    newWorld()
    W.lineGUIDs[94] = "Player-4373-0000005E"
    become("甲 一")
    note("某 人", "a || b", 94)
    W.Slash("share")
    tick("某 人")
    sendTo("乙 二")
    become("乙 二")
    W.Deliver()
    accept()
    W.Slash("share")
    tick("某 人")
    sendTo("甲 一")
    become("甲 一")
    W.Deliver()
    accept()
    eq(#ChatArchiveDB.lists.note["某 人"].notes, 1)
end)

test("notes written in the same second keep their order through a share", function()
    newWorld()
    W.lineGUIDs[95] = "Player-4373-0000005F"
    become("甲 一")
    local lines = {}
    for i = 12, 1, -1 do lines[#lines + 1] = "第" .. i .. "行" end
    menuItem(W.UnitMenu("MENU_UNIT_FRIEND", { name = "某 人", lineID = 95 }), "加入黑名单").choose()
    fillDialog(table.concat(lines, "\n"))
    eq(ChatArchiveDB.lists.black["某 人"].notes[12].text, "第1行")
    W.Slash("share")
    tick("某 人")
    sendTo("乙 二")
    become("乙 二")
    W.Deliver()
    accept()
    local notes = ChatArchiveDB.lists.black["某 人"].notes
    for i = 1, 12 do eq(notes[i].text, "第" .. (13 - i) .. "行") end
end)

test("one share naming the same GUID twice makes one entry", function()
    newWorld()
    become("乙 二")
    craft("甲 一", "a3", { entries = {
        { k = "black", n = "旧 名", g = "Player-4373-00000060", a = W.now, notes = { { t = "一", a = W.now, b = "甲 一" } } },
        { k = "black", n = "新 名", g = "Player-4373-00000060", a = W.now, notes = { { t = "二", a = W.now + 1, b = "甲 一" } } },
    } })
    accept()
    eq(ChatArchiveDB.lists.black["新 名"], nil)
    eq(#ChatArchiveDB.lists.black["旧 名"].notes, 2)
end)

test("an answer goes through the send queue, so throttling cannot lose it", function()
    newWorld()
    become("乙 二")
    craft("甲 一", "a4", { entries = { { k = "note", n = "某 人", notes = { { t = "x", a = W.now, b = "甲 一" } } } } })
    W.sendResults = { 3 }
    accept()
    local answer = W.addonOut[#W.addonOut]
    eq(answer.message, "R:a4:1")
    eq(answer.target, "甲 一")
end)

test("only the recipient can answer a share", function()
    newWorld()
    become("甲 一")
    note("某 人", "x", 96)
    W.Slash("share")
    tick("某 人")
    sendTo("乙 二")
    local id = W.addonOut[1].message:match("^S:(%x+):")
    W.prints = {}
    W.Fire("CHAT_MSG_ADDON", "ChatArchive", "R:" .. id .. ":1", "WHISPER", "路人 丙", "甲 一", 0, 0, "", 0)
    eq(#W.prints, 0, "a third player's answer is ignored")
    W.Fire("CHAT_MSG_ADDON", "ChatArchive", "R:" .. id .. ":0", "WHISPER", "乙二", "甲 一", 0, 0, "", 0)
    has(W.prints[#W.prints], "乙二 拒绝了你分享的名单", "the recipient's answer counts, however the name is spelled")
end)

test("a declined sender waits a minute before offering again", function()
    newWorld()
    become("乙 二")
    craft("甲 一", "a5", { entries = { { k = "note", n = "某 人", notes = {} } } })
    decline()
    craft("甲 一", "a6", { entries = { { k = "note", n = "某 人", notes = {} } } })
    eq(offerShown(), false)
    W.now = W.now + 61
    craft("甲 一", "a7", { entries = { { k = "note", n = "某 人", notes = {} } } })
    eq(offerShown(), true)
end)

test("the share item is not offered where a whisper cannot reach", function()
    newWorld()
    become("甲 一")
    for _, which in ipairs({ "ENEMY_PLAYER", "FRIEND_OFFLINE" }) do
        for _, item in ipairs(W.UnitMenu("MENU_UNIT_" .. which, { name = "某 人", which = which })) do
            if item.text == "把名单分享给对方" then error("offered on " .. which) end
        end
    end
    menuItem(W.UnitMenu("MENU_UNIT_FRIEND", { name = "某 人", which = "FRIEND" }), "把名单分享给对方")
end)

test("the share window opens from the lists page and, with the name filled in, from a player's menu", function()
    newWorld()
    become("甲 一")
    W.Slash("note")
    W.Run(ChatArchiveFrame.Blacklist.Share, "OnClick")
    eq(ChatArchiveShareFrame:IsShown(), true)
    eq(ChatArchiveShareFrame.Recipient:GetText(), "")
    W.Run(ChatArchiveShareFrame.Send, "OnClick")
    has(ChatArchiveShareFrame.Status:GetText(), "请输入要发给的玩家名字")
    ChatArchiveShareFrame.Recipient:SetText("乙 二")
    W.Run(ChatArchiveShareFrame.Send, "OnClick")
    has(ChatArchiveShareFrame.Status:GetText(), "请至少勾选一个人或一条记录")

    menuItem(W.UnitMenu("MENU_UNIT_FRIEND", { name = "朋友 丁", lineID = 90 }), "把名单分享给对方").choose()
    eq(ChatArchiveShareFrame.Recipient:GetText(), "朋友 丁")
end)

test("the GUID map forgets senders the archive no longer holds", function()
    local ns = fresh()
    ns.Store.Settings().maxRows = 1
    W.Chat("CHANNEL", "刷屏", "路人 甲", { channelBaseName = "交易", guid = "Player-WARRIOR-1" })
    W.Chat("SAY", "留下", "路人 乙", { guid = "Player-WARRIOR-2" })
    eq(ns.Store.NameForGUID("Player-WARRIOR-1"), "路人 甲", "channel senders are known")
    ns = W.Reload()
    eq(ns.Store.NameForGUID("Player-WARRIOR-1"), nil)
    eq(ns.Store.NameForGUID("Player-WARRIOR-2"), "路人 乙")
end)

-- Text -------------------------------------------------------------------------------------------

local ADDON = (arg[0]:match("^(.*)/tests/") or ".") .. "/ChatArchive/"

test("every text key the code uses exists in English, and translations only use English keys", function()
    local ns = fresh()
    local enUS = ns.Locales.enUS
    local used = {}
    local toc = assert(io.open(ADDON .. "ChatArchive.toc")):read("*a")
    for file in toc:gmatch("([%w_]+%.lua)") do
        local source = assert(io.open(ADDON .. file)):read("*a")
        for key in source:gmatch("L%.([%u_]+)") do used[key] = file end
        -- The lists' text keys, named in Social.lua's KINDS table.
        for field, key in source:gmatch('(%a+) = "([%u_]+)"') do
            if field == "tooltip" or field == "added" or field == "removed" or field == "byName"
                or field == "empty" or field == "former" then
                used[key] = file
            end
        end
    end
    for _, cat in ipairs(ns.Store.CATEGORIES) do used["CAT_" .. cat] = "Query.lua" end
    for key, file in pairs(used) do
        if enUS[key] == nil then error("missing English text " .. key .. " (" .. file .. ")") end
    end
    for locale, texts in pairs(ns.Locales.translations) do
        for key in pairs(texts) do
            if enUS[key] == nil then error(locale .. " has a key English lacks: " .. key) end
        end
    end
end)

test("an English client shows English throughout", function()
    W.locale = "enUS"
    fresh()
    W.Chat("WHISPER_INFORM", "hello", "Jaina Proudmoore")
    W.Chat("CHANNEL", "wts", "Merchant Bob", { channelBaseName = "Trade - Stormwind", zoneChannelID = 2 })
    W.Fire("CHAT_MSG_SAY", W.Secret(), W.Secret(), "", "", "", "", 0, 0, "", 0, 9, W.Secret(), 0)
    local lines = search("")
    W.locale = nil
    has(lines[1], "|cff8080802026-11-20 21:00|r")
    has(lines[2], "[Trade]|h |Hplayer:Merchant Bob|h[Merchant Bob]|h: wts")
    has(lines[1], "To |Hplayer:Jaina Proudmoore|h[Jaina Proudmoore]|h: hello")
    has(lines[3], "Not recorded: 1 (chat is restricted here")
    has(ChatArchiveFrame.Status:GetText(), "Matches: 3")
    eq(ChatArchiveFrame.BlacklistButton:GetText(), "Lists")
    local all = table.concat(lines, "\n") .. ChatArchiveFrame.Status:GetText()
    if all:find("[\228-\233][\128-\191][\128-\191]") then error("Chinese text on an English client: " .. all) end
end)

-- Text as the player reads it: links, textures, atlases and colour codes taken out.
local function Plain(text)
    text = tostring(text):gsub("||", "\1")
    text = text:gsub("|H.-|h", ""):gsub("|h", ""):gsub("|T.-|t", ""):gsub("|A.-|a", "")
        :gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    return (text:gsub("\1", "|"))
end

-- Everything ChatArchive shows in one session on this client: chat lines of each kind, the search window
-- and each of its pages, the list dialog, player menus, tooltips, warnings, the share window and the offer
-- the receiver sees, and its chat messages. fx: the session's names and words, in the client's language.
local function ShownTexts(fx)
    local texts = {}
    local function gather(list) for _, t in ipairs(list) do texts[#texts + 1] = t end end
    local function gatherMenu(items) for _, item in ipairs(items) do texts[#texts + 1] = item.text end end
    local function gatherObjects()
        for _, o in ipairs(W.Objects()) do
            gather(rawget(o, "history") or {})
            local title = rawget(o, "title")
            if title and title ~= "" then texts[#texts + 1] = title end
            for _, m in ipairs(rawget(o, "messages") or {}) do texts[#texts + 1] = m.text end
            gather(rawget(o, "lines") or {})
        end
        gather(W.prints)
    end

    newWorld()
    W.realm = fx.realm
    local ns = become(fx.me)
    local L = ns.L
    W.lineGUIDs[71], W.lineGUIDs[72] = "Player-MAGE-71", "Player-ROGUE-72"
    W.races["Player-MAGE-71"] = fx.race
    W.friends = { { sessionID = 9, battleTag = fx.account .. "#1", accountName = fx.account, note = fx.words,
        character = { name = fx.friend, guid = "Player-MAGE-71", level = 30, area = fx.area } } }
    W.friendList = { { name = fx.rogue, guid = "Player-ROGUE-72", level = 20, area = fx.area, notes = fx.words } }
    W.Chat("BN_WHISPER", fx.words, fx.account, { bnSenderID = 9 })
    W.Chat("SAY", fx.words, fx.friend, { lineID = 71, guid = "Player-MAGE-71" })
    W.Chat("GUILD", fx.words, fx.friend, { lineID = 71, guid = "Player-MAGE-71" })
    W.Chat("WHISPER", fx.words, fx.rogue, { lineID = 72, guid = "Player-ROGUE-72" })
    W.Chat("WHISPER_INFORM", fx.words, fx.rogue)
    W.Chat("CHANNEL", fx.words, fx.friend, { channelName = "2. " .. fx.channel, channelBaseName = fx.channel, zoneChannelID = 2 })
    W.Fire("CHAT_MSG_SAY", W.Secret(), W.Secret(), "", "", "", "", 0, 0, "", 0, 9, W.Secret(), 0)

    -- Each list from a name's menu, then the menu of a listed player.
    gatherMenu(W.UnitMenu("MENU_UNIT_FRIEND", { name = fx.friend, lineID = 71 }))
    for _, item in ipairs({ { L.GOOD_ADD, fx.friend, 71 }, { L.NOTE_ADD, fx.friend, 71 }, { L.BLACKLIST_ADD, fx.rogue, 72 } }) do
        menuItem(W.UnitMenu("MENU_UNIT_FRIEND", { name = item[2], lineID = item[3] }), item[1]).choose()
        fillDialog(fx.words)
    end
    gatherMenu(W.UnitMenu("MENU_UNIT_FRIEND", { name = fx.friend, lineID = 71 }))
    W.now = W.now + 86400
    menuItem(W.UnitMenu("MENU_UNIT_FRIEND", { name = fx.friend, lineID = 71 }), L.NOTE_EDIT).choose()
    fillDialog(fx.words .. "\n" .. fx.words .. "!")

    -- A name typed on the lists page, which only the name identifies.
    local panel = openBlacklist()
    typeInto(panel.Name, fx.typed)
    panel.Reason:SetText(fx.words)
    W.Run(panel.Add, "OnClick")
    W.Run(panel.Add, "OnClick")
    for _, kind in ipairs({ "black", "good", "note" }) do W.Slash(kind) end

    W.Slash("after:2026-13-45")
    search("")
    W.Run(ChatArchiveFrame.Copy, "OnClick")
    gatherMenu(W.Menu(ChatArchiveFrame.Channels))
    gatherMenu(W.Menu(ChatArchiveFrame.Characters))
    W.Run(ChatArchiveFrame.SettingsButton, "OnClick")
    W.Run(ChatArchiveFrame.Settings, "OnShow")
    texts[#texts + 1] = StaticPopupDialogs.CHATARCHIVE_CLEAR.text
    texts[#texts + 1] = StaticPopupDialogs.CHATARCHIVE_FORGET.text:format(fx.other)

    gather(hover(fx.friend, 71))
    gather(hover(fx.rogue, 72))
    texts[#texts + 1] = W.ChatName("CHAT_MSG_BN_WHISPER", fx.account, fx.account, nil, 0, 9)
    GameTooltip.lines = {}
    W.Run(ChatArchiveFrame.Results, "OnHyperlinkEnter", "BNplayer:" .. fx.account .. ":9:0:BN_WHISPER:0")
    gather(GameTooltip.lines)
    GameTooltip.lines = {}
    W.Run(ChatArchiveChatButton, "OnEnter")
    gather(GameTooltip.lines)
    W.Run(ChatArchiveChatButton, "OnClick", "RightButton")
    gatherMenu(W.ContextMenu())

    W.Fire("PARTY_INVITE_REQUEST", fx.rogue:match("^%S+"), false, false, false, true, false, false, "Player-ROGUE-72", false)
    W.party.party1 = { name = fx.rogue:match("^%S+"), surname = fx.rogue:match("%s(.+)$"), guid = "Player-ROGUE-72" }
    W.Fire("GROUP_ROSTER_UPDATE")
    W.party.party1 = nil
    W.Slash("help")

    W.Slash("share")
    W.Run(ChatArchiveShareFrame.Send, "OnClick")
    tick(fx.friend)
    sendTo(fx.other)
    gatherObjects()

    become(fx.other)
    W.Deliver()
    accept()
    gatherObjects()
    return texts
end

-- Commands and search keywords are the same on every client, as are /reload, Ctrl and PvP in the game.
local SAME_IN_EVERY_LANGUAGE = {
    cha = true, reload = true, ctrl = true, c = true, pvp = true,
    black = true, good = true, note = true, share = true,
    from = true, ["in"] = true, after = true, before = true,
    guild = true, officer = true, party = true, raid = true, instance = true, whisper = true, bn = true,
    say = true, yell = true, emote = true,
}

test("an English client shows no Chinese anywhere", function()
    W.locale = "enUS"
    local ok, texts = pcall(ShownTexts, { me = "Ada Lovelace", friend = "Bram Redfen", rogue = "Silas Crow",
        other = "Cora Vale", typed = "Dirk Stone", channel = "Trade - City", realm = "Silvermoon",
        race = "Human", words = "selling ore", account = "Ada", area = "Ironforge" })
    W.locale = nil
    if not ok then error(texts, 0) end
    eq(#texts > 100, true, "the session showed a lot of text")
    local all = table.concat(texts, "\n")
    for _, shown in ipairs({ "Battle.net friend: Ada", "Playing Bram Redfen", "Level 30, Ironforge", "Note: selling ore",
                             "Ada (Bram Redfen, selling ore)" }) do
        has(all, shown, "friends' text is in the scan")
    end
    local friendLine = false
    for _, text in ipairs(texts) do friendLine = friendLine or text == "Friend" end
    eq(friendLine, true, "an in-game friend's tooltip line")
    for _, text in ipairs(texts) do
        if Plain(text):find("[\228-\233][\128-\191][\128-\191]") then error("Chinese on an English client: " .. text) end
    end
end)

test("a client in a language ChatArchive has no text for shows it in English, its buttons too", function()
    W.locale = "deDE"
    local ok, texts = pcall(ShownTexts, { me = "Ada Lovelace", friend = "Bram Redfen", rogue = "Silas Crow",
        other = "Cora Vale", typed = "Dirk Stone", channel = "Handel - Sturmwind", realm = "Silbermond",
        race = "Mensch", words = "verkaufe Erz", account = "Ada", area = "Eisenschmiede" })
    W.locale = nil
    if not ok then error(texts, 0) end
    eq(#texts > 100, true, "the session showed a lot of text")
    local all = table.concat(texts, "\n")
    for _, shown in ipairs({ "Battle.net friend: Ada", "Playing Bram Redfen", "Note: verkaufe Erz" }) do
        has(all, shown, "ChatArchive's own text, in English")
    end
    for _, text in ipairs(texts) do
        if Plain(text):find("[\228-\233][\128-\191][\128-\191]") then error("Chinese on a German client: " .. text) end
    end
    local popup = StaticPopupDialogs.CHATARCHIVE_CLEAR
    eq(popup.button1, "Yes")
    eq(popup.button2, "No")
    local gameWords, shown = { Ja = true, Nein = true, Annehmen = true, Abbrechen = true }, {}
    for _, text in ipairs(texts) do
        if gameWords[text] then error("the game's \"" .. text .. "\" on a ChatArchive button") end
        shown[text] = true
    end
    eq(shown.Accept and shown.Cancel, true, "the note and share windows' buttons, in English")
end)

test("a Chinese client shows no English, except commands and the game's own terms", function()
    local texts = ShownTexts({ me = "林风 远行", friend = "好心 人", rogue = "骗子 张三", other = "乙 二",
        typed = "路人 甲", channel = "交易 - 暴风城", realm = "影之哀伤", race = "人类", words = "收矿",
        account = "小明", area = "铁炉堡" })
    eq(#texts > 100, true, "the session showed a lot of text")
    local all = table.concat(texts, "\n")
    for _, shown in ipairs({ "战网好友：小明", "正在玩 好心 人", "30 级，铁炉堡", "备注：收矿", "游戏好友", "小明（好心 人，收矿）" }) do
        has(all, shown, "friends' text is in the scan")
    end
    for _, text in ipairs(texts) do
        for word in Plain(text):gmatch("%a+") do
            if not SAME_IN_EVERY_LANGUAGE[word:lower()] then error("English \"" .. word .. "\" on a Chinese client: " .. text) end
        end
    end
end)

test("the AddOns list names and describes the addon in each client's language", function()
    local toc = assert(io.open(ADDON .. "ChatArchive.toc")):read("*a")
    local function field(name) return toc:match("\n## " .. name:gsub("%-", "%%-") .. ": ([^\n]*)") end
    for _, name in ipairs({ "Title", "Notes" }) do
        eq(field(name):find("[\228-\233][\128-\191][\128-\191]"), nil, name .. " in English")
        for _, locale in ipairs({ "zhCN", "zhTW" }) do
            local text = assert(field(name .. "-" .. locale), name .. "-" .. locale .. " missing")
            eq(text:find("%a"), nil, name .. "-" .. locale .. " without English")
        end
    end
end)

-- WoW reads | as the start of an escape (|cAARRGGBB colour, |r its end, |T texture, |H link, |A atlas,
-- |n line break); a | meant as text is written ||.
test("a | in any text is one of WoW's escapes, or written || to show a |", function()
    local ns = fresh()
    local tables = { enUS = ns.Locales.enUS }
    for locale, texts in pairs(ns.Locales.translations) do tables[locale] = texts end
    for locale, texts in pairs(tables) do
        for key, value in pairs(texts) do
            local s, at, coloured = tostring(value):gsub("||", ""), 1, false
            while true do
                at = s:find("|", at, true)
                if not at then break end
                local c = s:sub(at + 1, at + 1)
                if c == "c" and s:sub(at + 2, at + 9):match("^%x%x%x%x%x%x%x%x$") then
                    coloured = true
                elseif c == "r" and coloured then
                    coloured = false
                elseif not c:match("^[TtHhAan]$") then
                    error(locale .. " " .. key .. " has a | WoW won't show: " .. s:sub(math.max(1, at - 12), at + 12))
                end
                at = at + 2
            end
        end
    end
end)

test("slash help prints the syntax", function()
    fresh()
    W.prints = {}
    W.Slash("help")
    has(W.prints[1], "from:")
end)

test("a name typed in another case is still that player, and not taken for renamed", function()
    fresh()
    local panel = openBlacklist()
    typeInto(panel.Name, "bram redfen")
    panel.Reason:SetText("骗金")
    W.Run(panel.Add, "OnClick")
    eq(W.ChatName("CHAT_MSG_SAY", "Bram", "Bram Redfen", "Player-MAGE-9"), "Bram |TInterface\\AddOns\\ChatArchive\\Media\\Black:0|t")
end)

-- Enemy players and nameplates -------------------------------------------------------------------------

local ENEMY = { name = "敌人", surname = "甲", guid = "Player-4373-000000E1" }

test("an enemy player's portrait menu records them by their GUID, without the share item", function()
    fresh()
    W.units.target = ENEMY
    local items = W.UnitMenu("MENU_UNIT_ENEMY_PLAYER", { unit = "target", name = "敌人", surname = "甲", which = "ENEMY_PLAYER" })
    for _, item in ipairs(items) do
        if item.text == "把名单分享给对方" then error("an addon whisper cannot reach the other faction") end
    end
    menuItem(items, "记一件好事")
    menuItem(items, "记一件事")
    menuItem(items, "加入黑名单").choose()
    eq(ChatArchiveNoteDialog.Warning:GetText(), "", "the unit's GUID was taken")
    fillDialog("荆棘谷蹲我", "把 敌人 甲 加入黑名单")
    eq(W.ChatName("CHAT_MSG_SAY", "改名", "改名 了", ENEMY.guid), "改名 |TInterface\\AddOns\\ChatArchive\\Media\\Black:0|t|cffff2020（原名 敌人 甲）|r")
end)

test("a listed player's nameplate shows their marks right after the name, as in chat", function()
    fresh()
    W.units.target = ENEMY
    menuItem(W.UnitMenu("MENU_UNIT_ENEMY_PLAYER", { unit = "target", name = "敌人", surname = "甲", which = "ENEMY_PLAYER" }), "加入黑名单").choose()
    fillDialog("荆棘谷蹲我")
    W.units.nameplate1 = ENEMY
    local plate = W.ShowPlate("nameplate1")
    eq(table.concat(W.PlateIcons("nameplate1"), ","), "Black")
    local point = W.PlateMark("nameplate1").points[1]
    eq(point.rel, plate.UnitFrame.name, "by the name")
    eq(point.point .. ">" .. point.relPoint, "LEFT>CENTER", "a centred name")
    eq(point.x, plate.UnitFrame.name:GetStringWidth() / 2 + 2, "just past its last letter")
    W.units.nameplate2 = { name = "路人", surname = "乙", guid = "Player-4373-000000E2" }
    W.ShowPlate("nameplate2")
    eq(#W.PlateIcons("nameplate2"), 0, "no mark on someone not on a list")
    menuItem(W.UnitMenu("MENU_UNIT_ENEMY_PLAYER", { unit = "nameplate1", name = "敌人", surname = "甲", which = "ENEMY_PLAYER" }), "记一件事").choose()
    fillDialog("后来帮我打了精英怪")
    eq(table.concat(W.PlateIcons("nameplate1"), ","), "Black,Note", "every list it is on, updated at once")
    menuItem(W.UnitMenu("MENU_UNIT_ENEMY_PLAYER", { unit = "nameplate1", name = "敌人", surname = "甲", which = "ENEMY_PLAYER" }), "移出黑名单").choose()
    eq(table.concat(W.PlateIcons("nameplate1"), ","), "Note")
    W.HidePlate("nameplate1")
    W.units.nameplate3 = ENEMY
    W.plates.nameplate3 = plate
    W.Fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
    W.FlushTimers()
    eq(table.concat(W.PlateIcons("nameplate3"), ","), "Note", "a reused nameplate shows its new unit's marks")
end)

test("on Daylight UI's nameplates the marks follow its name; with no name shown, the health bar", function()
    fresh()
    W.daylight = true
    W.Login(nil)
    W.units.target = ENEMY
    menuItem(W.UnitMenu("MENU_UNIT_ENEMY_PLAYER", { unit = "target", name = "敌人", surname = "甲", which = "ENEMY_PLAYER" }), "记一件好事").choose()
    fillDialog("帮我打了精英怪")
    W.units.nameplate1 = ENEMY
    W.ShowPlate("nameplate1")
    local point = W.PlateMark("nameplate1").points[1]
    eq(point.rel, W.daylightPlates.nameplate1.name, "the name Daylight UI shows, not the game's hidden one")

    W.daylight = nil
    W.Login(ChatArchiveDB)
    W.units.nameplate2 = ENEMY
    local plate = W.ShowPlate("nameplate2", { nameHidden = true })
    point = W.PlateMark("nameplate2").points[1]
    eq(point.rel, plate.UnitFrame.HealthBarsContainer)
    eq(point.point .. ">" .. point.relPoint, "RIGHT>LEFT")
end)

test("a good deed by someone on the other side shows the thumbs-up on their nameplate", function()
    fresh()
    W.units.target = ENEMY
    menuItem(W.UnitMenu("MENU_UNIT_ENEMY_PLAYER", { unit = "target", name = "敌人", surname = "甲", which = "ENEMY_PLAYER" }), "记一件好事").choose()
    fillDialog("没动手，还帮我打了很难打的怪")
    W.units.nameplate1 = ENEMY
    W.ShowPlate("nameplate1")
    eq(table.concat(W.PlateIcons("nameplate1"), ","), "Good")
end)

test("a game plate that once carried a unit addons may not touch still shows marks for the next unit on it", function()
    fresh()
    W.units.target = ENEMY
    menuItem(W.UnitMenu("MENU_UNIT_ENEMY_PLAYER", { unit = "target", name = "敌人", surname = "甲", which = "ENEMY_PLAYER" }), "记一件好事").choose()
    fillDialog("帮我打了精英怪")
    W.units.nameplate1 = ENEMY
    local plate = W.ShowPlate("nameplate1")
    eq(table.concat(W.PlateIcons("nameplate1"), ","), "Good")
    W.HidePlate("nameplate1")
    W.units.nameplate2 = ENEMY
    W.ShowPlate("nameplate2", { reuse = plate, poisons = true })
    eq(#W.PlateIcons("nameplate2"), 0, "nothing can go on that plate")
    W.HidePlate("nameplate2")
    W.units.nameplate3 = ENEMY
    W.ShowPlate("nameplate3", { reuse = plate })
    eq(table.concat(W.PlateIcons("nameplate3"), ","), "Good", "the same game plate, now with a unit addons may touch")
end)

test("no mark, and no error, on a nameplate kept from addons, a secret unit or a creature", function()
    fresh()
    W.units.target = ENEMY
    menuItem(W.UnitMenu("MENU_UNIT_ENEMY_PLAYER", { unit = "target", name = "敌人", surname = "甲", which = "ENEMY_PLAYER" }), "加入黑名单").choose()
    fillDialog("荆棘谷蹲我")
    W.units.nameplate1 = ENEMY
    W.ShowPlate("nameplate1", { forbidden = true })
    eq(#W.PlateIcons("nameplate1"), 0, "forbidden")
    W.units.nameplate2 = { name = W.Secret(), guid = W.Secret() }
    W.ShowPlate("nameplate2")
    eq(#W.PlateIcons("nameplate2"), 0, "secret")
    W.units.nameplate3 = { name = "敌人", surname = "甲", guid = ENEMY.guid, npc = true }
    W.ShowPlate("nameplate3")
    eq(#W.PlateIcons("nameplate3"), 0, "a creature")
end)

-- Servers -------------------------------------------------------------------------------------------
-- One account plays on several servers; each server's archive stands alone. On Forever a server is the
-- realm id in the character's GUID (W.realmID), since its realm name is empty.

local function playOn(player, realmID)
    W.player, W.realmID = player, realmID
    return W.Reload()
end

local ZONE_TRADE = { zoneChannelID = 2, channelBaseName = "交易 - 暴风城", channelName = "2. 交易 - 暴风城" }
local WORLD = { channelBaseName = "大脚世界频道", channelName = "5. 大脚世界频道" }

test("a busy server does not push a quiet server's history out", function()
    fresh()
    playOn("白鹭 晚晴", 4372)
    for i = 1, 3 do W.Chat("SAY", "安静 " .. i, "路人 甲") end
    local ns = playOn("青崖 不语", 4373)
    ns.Store.Settings().maxRows = 10
    for i = 1, 30 do W.Chat("SAY", "热闹 " .. i, "路人 乙") end
    W.Reload()
    eq(#search(""), 10, "the busy server keeps its limit")
    W.Run(ChatArchiveFrame.SettingsButton, "OnClick")
    W.Run(ChatArchiveFrame.Settings, "OnShow")
    eq(ChatArchiveFrame.Settings.Stored:GetText(), "本服务器已保存 10 条消息（所有服务器共 13 条）")
    playOn("白鹭 晚晴", 4372)
    eq(#search(""), 3, "the quiet server keeps everything")
end)

test("a channel of the same name on two servers shares nothing; on one server it is shared", function()
    fresh()
    playOn("白鹭 晚晴", 4372)
    W.Chat("CHANNEL", "暴风城交易", "商人 甲", ZONE_TRADE)
    W.Chat("CHANNEL", "世界频道", "商人 甲", WORLD)
    playOn("林风 远行", 4372)
    W.Chat("CHANNEL", "同服的交易", "商人 乙", ZONE_TRADE)
    W.Chat("CHANNEL", "同服的世界", "商人 乙", WORLD)
    eq(#search(""), 4, "an alt on the same server shares both channels")
    playOn("青崖 不语", 4373)
    W.Chat("CHANNEL", "别的服交易", "商人 丙", ZONE_TRADE)
    W.Chat("CHANNEL", "别的服世界", "商人 丙", WORLD)
    local lines = search("")
    eq(#lines, 2)
    has(lines[1], "别的服交易")
    has(lines[2], "别的服世界")
end)

local STORMWIND = { zoneChannelID = 1, channelBaseName = "综合 - 暴风城", channelName = "1. 综合 - 暴风城" }

test("an archive from before servers were told apart keeps every line and moves old channel lines to their server", function()
    fresh()
    local scope = "z::Alliance:综合 - 暴风城"
    local saved = {
        version = 1,
        -- 老号 一 has not logged in since; a line it said itself carries its GUID, and so its server.
        strings = { "路人 甲", "白鹭 晚晴", scope, "综合", "老号 一", "Player-4372-000000BB" },
        rows = {
            { W.now - 100, "CHANNEL", 1, "旧的综合频道", 4, 2, 0, false, 0, 3 },
            { W.now - 95, "CHANNEL", 1, "老号听到的", 4, 5, 0, false, 0, 3 },
            { W.now - 94, "SAY", 5, "老号自己说的", 0, 5, 0, false, 6, 0 },
            { W.now - 90, "SAY", 1, "旧的说话", 0, 2, 0, false, 0, 0 },
        },
        members = {
            ["白鹭 晚晴"] = { [scope] = true },
            ["林风 远行"] = { [scope] = true },
            ["青崖 不语"] = { [scope] = true },
            ["老号 一"] = { [scope] = true },
        },
    }
    W.player, W.realmID = "白鹭 晚晴", 4372
    W.Login(saved)
    eq(#search(""), 3, "nothing dropped; the alt that has not logged in is known by its own line")
    W.Chat("CHANNEL", "升级后的综合频道", "路人 乙", STORMWIND)
    playOn("林风 远行", 4372)
    local lines = search("")
    eq(#lines, 3, "the same server's alt shares old and new lines without hearing the channel again")
    has(lines[1], "旧的综合频道")
    has(lines[2], "老号听到的")
    has(lines[3], "升级后的综合频道")
    playOn("新号 二", 4372)
    W.Chat("CHANNEL", "新号听到的", "路人 丙", STORMWIND)
    eq(#search(""), 4, "an alt made after the upgrade joins the same history")
    playOn("青崖 不语", 4373)
    eq(#search(""), 0, "another server's character does not")
end)

test("Battle.net whispers belong to the account: a server's deletion and a busy server leave them", function()
    fresh()
    W.friends = { { battleTag = "Friend#1234", accountName = "|Kq7|k", sessionID = 7 } }
    playOn("白鹭 晚晴", 4372)
    local ns = playOn("青崖 不语", 4373)
    W.Chat("BN_WHISPER", "战网找你", "|Kq7|k", { bnSenderID = 7 })
    ns.Store.Settings().maxRows = 5
    for i = 1, 20 do W.Chat("SAY", "热闹 " .. i, "路人 乙") end
    W.Reload()
    has(table.concat(search(""), "\n"), "战网找你", "not pushed out by the busy server that heard it")
    StaticPopupDialogs.CHATARCHIVE_CLEAR.OnAccept()
    local lines = search("")
    eq(#lines, 1, "the server's deletion leaves the account's whisper")
    has(lines[1], "战网找你")
    playOn("白鹭 晚晴", 4372)
    has(search("")[1], "战网找你", "and every server still sees it")
end)

test("a server learnt only once the player is in the world is counted from that login", function()
    fresh()
    local saved = {
        version = 1,
        strings = { "路人 甲", "白鹭 晚晴" },
        rows = {
            { W.now - 30, "SAY", 1, "一", 0, 2, 0, false, 0, 0 },
            { W.now - 20, "SAY", 1, "二", 0, 2, 0, false, 0, 0 },
            { W.now - 10, "SAY", 1, "三", 0, 2, 0, false, 0, 0 },
        },
    }
    W.player, W.realmID, W.guidLate = "白鹭 晚晴", 4372, true
    W.Login(saved)
    search("")
    W.Run(ChatArchiveFrame.SettingsButton, "OnClick")
    W.Run(ChatArchiveFrame.Settings, "OnShow")
    eq(ChatArchiveFrame.Settings.Stored:GetText(), "本服务器已保存 3 条消息（所有服务器共 3 条）")
end)

test("a channel line heard before the server is known is kept, unshared", function()
    fresh()
    W.noPlayerGUID = true
    playOn("白鹭 晚晴", 4372)
    W.Chat("CHANNEL", "服务器未知时", "商人 甲", WORLD)
    eq(#search(""), 1, "its recorder still has it")
    W.noPlayerGUID = nil
    playOn("林风 远行", 4372)
    W.Chat("CHANNEL", "知道了", "商人 乙", WORLD)
    local lines = search("")
    eq(#lines, 1)
    has(lines[1], "知道了")
end)

test("deleting the history empties this server's archive only", function()
    fresh()
    playOn("白鹭 晚晴", 4372)
    W.Chat("SAY", "这个服", "路人 甲")
    playOn("青崖 不语", 4373)
    W.Chat("SAY", "那个服", "路人 乙")
    playOn("林风 远行", 4372)
    W.Chat("SAY", "同服小号", "路人 丙")
    search("")
    has(StaticPopupDialogs.CHATARCHIVE_CLEAR.text, "本服务器")
    W.Run(ChatArchiveFrame.SettingsButton, "OnClick")
    StaticPopupDialogs.CHATARCHIVE_CLEAR.OnAccept()
    eq(ChatArchiveFrame.Settings.Stored:GetText(), "本服务器已保存 0 条消息（所有服务器共 1 条）")
    W.Run(ChatArchiveFrame.SettingsButton, "OnClick")
    eq(#search(""), 0)
    playOn("白鹭 晚晴", 4372)
    eq(#search(""), 0, "the same server's other characters too")
    playOn("青崖 不语", 4373)
    local lines = search("")
    eq(#lines, 1, "the other server keeps its history")
    has(lines[1], "那个服")
end)

test("an entry someone shares about one of the account's characters shows no mark anywhere, but is listed", function()
    fresh()
    playOn("白鹭 晚晴", 4372)
    W.Chat("SAY", "白鹭说的", "白鹭 晚晴", { guid = "Player-4372-0000000A" })
    playOn("林风 远行", 4372)
    craft("坏 人", "c1", { entries = {
        { k = "black", n = "林风 远行", g = "Player-4372-0000000A", notes = { { t = "说我坏话" } } },
        { k = "note", n = "白鹭 晚晴", notes = { { t = "说小号坏话" } } },
        { k = "black", n = "真 骗子", g = "Player-4373-000000C1", notes = { { t = "真的骗子" } } },
    } })
    accept()
    eq(W.ChatName("CHAT_MSG_SAY", "林风", "林风 远行", "Player-4372-0000000A"), "林风", "no mark on one's own name")
    has(W.ChatName("CHAT_MSG_SAY", "真", "真 骗子", "Player-4373-000000C1"), "Black:0", "others in the same share are marked")
    W.units.nameplate1 = { name = "林风 远行", guid = "Player-4372-0000000A" }
    W.ShowPlate("nameplate1")
    eq(#W.PlateIcons("nameplate1"), 0, "nor on one's own nameplate")
    W.Chat("SAY", "我说的", "林风 远行", { guid = "Player-4372-0000000A" })
    hasNot(search("")[1], "Black:0", "nor in the archive")
    W.Choose(ChatArchiveFrame.Characters, "白鹭 晚晴")
    hasNot(W.Lines()[1], "Note:0", "nor on an alt")
    W.Slash("black")
    has(table.concat(listLines(ChatArchiveFrame.Blacklist), "\n"), "林风 远行", "still listed, to read or remove")
end)

test("after a rename, someone who takes the old name is not taken for oneself; one's own lines still are", function()
    fresh()
    W.Chat("SAY", "改名前说的", "林风 远行", { guid = "Player-4372-0000000A" })
    W.player = "新 名字"
    W.Reload()
    W.units.target = { name = "林风", surname = "远行", guid = "Player-4373-000000D1" }
    menuItem(W.UnitMenu("MENU_UNIT_PLAYER", { unit = "target", name = "林风", surname = "远行" }), "加入黑名单").choose()
    fillDialog("拿了我旧名字的骗子")
    has(W.ChatName("CHAT_MSG_SAY", "林风", "林风 远行", "Player-4372-0000000A"), "林风", "")
    eq(W.ChatName("CHAT_MSG_SAY", "林风", "林风 远行", "Player-4373-000000D1"),
        "林风 |TInterface\\AddOns\\ChatArchive\\Media\\Black:0|t", "the new holder of the old name is marked")
    W.units.nameplate1 = W.units.target
    W.ShowPlate("nameplate1")
    eq(table.concat(W.PlateIcons("nameplate1"), ","), "Black")
    craft("坏 人", "c2", { entries = { { k = "note", n = "新 名字", g = "Player-4372-0000000A", notes = { { t = "说我" } } } } })
    accept()
    eq(W.ChatName("CHAT_MSG_SAY", "新", "新 名字", "Player-4372-0000000A"), "新", "oneself under the new name: no mark")
    hasNot(table.concat(search(""), "\n"), "Note:0", "nor on one's own lines from before the rename")
end)

test("an alt that has not logged in since is known by the GUID on lines it said itself", function()
    fresh()
    local saved = {
        version = 1,
        strings = { "白鹭 晚晴", "Player-4372-0000000B" },
        rows = { { W.now - 60, "SAY", 1, "白鹭自己说的", 0, 1, 0, false, 2, 0 } },
    }
    W.player, W.realmID = "林风 远行", 4372
    W.Login(saved)
    craft("坏 人", "c3", { entries = { { k = "black", n = "白鹭 晚晴", g = "Player-4372-0000000B", notes = { { t = "说小号" } } } } })
    accept()
    search("")
    W.Choose(ChatArchiveFrame.Characters, "白鹭 晚晴")
    hasNot(W.Lines()[1], "Black:0")
end)

-- Realm clients -------------------------------------------------------------------------------------
-- Retail and the classic clients name players "Name-Realm" (this realm: 影之哀伤). Everything above is
-- Forever; these run on the fake's retail and classic models, which follow the differences
-- tools/check_api.py finds in Blizzard's interface source.

local BLACK_MARK = "|TInterface\\AddOns\\ChatArchive\\Media\\Black:0|t"
local NOTE_MARK = "|TInterface\\AddOns\\ChatArchive\\Media\\Note:0|t"

local function freshOn(client)
    fresh()
    W.client = client
    return W.Login(nil)
end

for _, client in ipairs({ "retail", "classic" }) do
    local function ctest(name, fn) test("[" .. client .. "] " .. name, fn) end

    ctest("a player typed in by name is the one chat shows as Name-Realm, and only on this realm", function()
        freshOn(client)
        local panel = openBlacklist()
        typeInto(panel.Name, "骗子")
        panel.Reason:SetText("交易频道骗金")
        W.prints = {}
        W.Run(panel.Add, "OnClick")
        has(W.prints[1], "已把 骗子-影之哀伤 加入黑名单")
        eq(W.ChatName("CHAT_MSG_SAY", "骗子", "骗子-影之哀伤", "Player-ROGUE-1"), "骗子 " .. BLACK_MARK)
        eq(W.ChatName("CHAT_MSG_SAY", "骗子", "骗子", "Player-ROGUE-1"), "骗子 " .. BLACK_MARK, "sender without a realm")
        eq(W.ChatName("CHAT_MSG_SAY", "骗子", "骗子-燃烧之刃", "Player-ROGUE-2"), "骗子", "another realm's 骗子")
    end)

    ctest("a name typed in another case, or with the realm's spaces, is still that player", function()
        freshOn(client)
        local panel = openBlacklist()
        typeInto(panel.Name, "bob-twisting nether")
        panel.Reason:SetText("骗金")
        W.Run(panel.Add, "OnClick")
        eq(W.ChatName("CHAT_MSG_SAY", "Bob", "Bob-TwistingNether", "Player-ROGUE-5"), "Bob " .. BLACK_MARK)
        W.Invite("Bob-TwistingNether", "Player-ROGUE-5")
        has(W.Warnings()[1], "骗金")
    end)

    ctest("a realm the client does not know yet at load leaves no nameless character behind", function()
        fresh()
        W.client, W.realmLate = client, true
        W.Login(nil)
        W.Chat("SAY", "你好", "萨尔-影之哀伤")
        search("")
        local menu = W.Menu(ChatArchiveFrame.Characters)
        eq(#menu, 1)
        eq(menu[1].text, "林风-影之哀伤")
    end)

    ctest("the sender box finds a realm typed with its spaces", function()
        freshOn(client)
        W.Chat("SAY", "外服的", "萨尔-燃烧之刃")
        W.Chat("SAY", "本服的", "萨尔")
        search("")
        ChatArchiveFrame.Sender:SetText("萨尔-燃烧 之刃")
        W.Run(ChatArchiveFrame.Sender, "OnEnterPressed")
        local lines = W.Lines()
        eq(#lines, 1)
        has(lines[1], "外服的")
    end)

    ctest("a deleted character's guild line kept for one on another realm keeps its sender's realm", function()
        freshOn(client)
        W.realm = "燃烧之刃"
        as("小号", 1001)
        W.Chat("GUILD", "外服公会聊天", "萨尔", { guid = "Player-WARRIOR-20" })
        W.realm = nil
        as("林风", 1001)
        search("")
        eq(W.Menu(ChatArchiveFrame.Characters)[1].text, "小号-燃烧之刃")
        StaticPopupDialogs.CHATARCHIVE_FORGET.OnAccept(nil, "小号-燃烧之刃")
        local lines = W.Lines()
        eq(#lines, 1)
        has(lines[1], "|Hplayer:萨尔-燃烧之刃", "not taken for this realm's 萨尔")
    end)

    ctest("a sender recorded without a realm on another realm is that realm's player", function()
        freshOn(client)
        W.realm = "燃烧之刃"
        W.Reload()
        W.Chat("SAY", "外服的萨尔", "萨尔", { guid = "Player-WARRIOR-20" })
        W.realm = nil
        W.Reload()
        local panel = openBlacklist()
        typeInto(panel.Name, "萨")
        eq(panel.Suggestions[1].label:GetText(), "萨尔-燃烧之刃", "suggested with the realm it was heard on")
        typeInto(panel.Name, "萨尔")
        panel.Reason:SetText("本服的萨尔")
        W.Run(panel.Add, "OnClick")
        W.Run(ChatArchiveFrame.BlacklistButton, "OnClick")
        W.Choose(ChatArchiveFrame.Characters, "林风-燃烧之刃")
        local lines = W.Lines()
        eq(#lines, 1)
        has(lines[1], "|Hplayer:萨尔-燃烧之刃")
        hasNot(lines[1], "Black:0", "not the 萨尔 blacklisted on this realm")
        ChatArchiveFrame.Sender:SetText("萨尔-燃烧之刃")
        W.Run(ChatArchiveFrame.Sender, "OnEnterPressed")
        eq(#W.Lines(), 1)
        ChatArchiveFrame.Sender:SetText("萨尔-影之哀伤")
        W.Run(ChatArchiveFrame.Sender, "OnEnterPressed")
        eq(#W.Lines(), 0)
    end)

    ctest("a same-realm player added from their unit menu is not taken for renamed when they speak", function()
        freshOn(client)
        W.units.target = { name = "毛人", guid = "Player-ROGUE-3" }
        local items = W.UnitMenu("MENU_UNIT_PLAYER", { unit = "target", name = "毛人" })
        menuItem(items, "加入黑名单").choose()
        fillDialog("骗金", "把 毛人-影之哀伤 加入黑名单")
        eq(ChatArchiveNoteDialog.Warning:GetText(), "", "the unit's GUID was taken")
        eq(W.ChatName("CHAT_MSG_SAY", "毛人", "毛人-影之哀伤", "Player-ROGUE-3"), "毛人 " .. BLACK_MARK)
        eq(W.ChatName("CHAT_MSG_SAY", "毛人", "毛人", "Player-ROGUE-3"), "毛人 " .. BLACK_MARK)
        has(W.ChatName("CHAT_MSG_SAY", "老实", "老实-影之哀伤", "Player-ROGUE-3"), "原名 毛人-影之哀伤",
            "renamed: still them, with the old name")
    end)

    ctest("a chat link's menu gives the name and realm apart; the entry keeps the realm", function()
        freshOn(client)
        W.lineGUIDs[7] = "Player-WARRIOR-7"
        menuItem(W.UnitMenu("MENU_UNIT_FRIEND", { name = "萨尔", server = "燃烧之刃", lineID = 7 }), "记一件事").choose()
        fillDialog("组过一次", "记下关于 萨尔-燃烧之刃 的一件事")
        eq(W.ChatName("CHAT_MSG_SAY", "萨尔", "萨尔-燃烧之刃", "Player-WARRIOR-7"), "萨尔 " .. NOTE_MARK)
        eq(W.ChatName("CHAT_MSG_SAY", "萨尔", "萨尔-影之哀伤", "Player-WARRIOR-8"), "萨尔")
    end)

    ctest("the own character's menu offers no list entries", function()
        freshOn(client)
        eq(#W.UnitMenu("MENU_UNIT_PLAYER", { unit = "player", name = "林风" }), 0)
    end)

    ctest("an invite from a blacklisted player warns, the GUID read where this client sends it", function()
        freshOn(client)
        W.units.target = { name = "毛人", guid = "Player-ROGUE-3" }
        menuItem(W.UnitMenu("MENU_UNIT_PLAYER", { unit = "target", name = "毛人" }), "加入黑名单").choose()
        fillDialog("骗金")
        W.Invite("老实", "Player-ROGUE-3")
        has(W.Warnings()[1], "老实")
        has(W.Warnings()[1], "骗金", "matched by GUID after a rename")
    end)

    ctest("right-clicking a name in the archive opens Blizzard's player menu with that line's GUID", function()
        freshOn(client)
        W.Chat("SAY", "我先说的", "马姆-燃烧之刃", { guid = "Player-ROGUE-50" })
        local link, text = search("")[1]:match("|H(player:[^|]+)|h(.-)|h")
        W.Run(ChatArchiveFrame.Results, "OnHyperlinkClick", link, text, "RightButton")
        local opened = W.dropdowns[#W.dropdowns]
        eq(opened.which, "FRIEND")
        eq(opened.name, "马姆-燃烧之刃")
        eq(opened.guid, "Player-ROGUE-50")
        eq(opened.ownerFrame, DEFAULT_CHAT_FRAME)
    end)

    ctest("an item link in the archive opens the item tooltip", function()
        freshOn(client)
        local item = "|cffa335ee|Hitem:19019::::::::60:::::|h[雷霆之怒]|h|r"
        W.Chat("SAY", "出 " .. item, "萨尔-影之哀伤")
        local link, text = search("")[1]:match("|H(item:[^|]+)|h(.-)|h")
        W.Run(ChatArchiveFrame.Results, "OnHyperlinkClick", link, text, "LeftButton")
        eq(ItemRefTooltip.hyperlink, link)
    end)

    ctest("the chat button stands on the chat bar without joining Blizzard's layout", function()
        freshOn(client)
        local point = ChatArchiveChatButton.points[1]
        eq(ChatArchiveChatButton.parent, ChatFrame1ButtonFrame)
        if client == "classic" then
            eq(point.rel, ChatFrame1ButtonFrame, "above the stacked buttons")
            eq(point.relPoint, "TOP")
            eq(rawget(ChatArchiveChatButton, "layoutIndex"), nil)
            ChatFrame1ButtonFrame.alpha = 0.2
            W.Run(ChatArchiveChatButton, "OnUpdate")
            eq(ChatArchiveChatButton.alpha, 0.2, "fades with the bar")
            ChatArchiveChatButton.mouseOver = true
            W.Run(ChatArchiveChatButton, "OnUpdate")
            eq(ChatArchiveChatButton.alpha, 1, "shows fully under the mouse")
        else
            eq(point.rel, ChatFrameMenuButton)
        end
    end)

    ctest("from:Name-Realm also finds this realm's player written without one", function()
        freshOn(client)
        W.Chat("SAY", "没写服", "萨尔")
        W.Chat("SAY", "外服的", "萨尔-燃烧之刃")
        eq(#search("from:萨尔"), 2)
        local lines = search("from:萨尔-影之哀伤")
        eq(#lines, 1)
        has(lines[1], "没写服")
    end)

    ctest("sharing: a recipient typed without a realm gets it, and their answer is taken", function()
        newWorld()
        W.client = client
        W.lineGUIDs[61] = "Player-4373-0000003D"
        become("甲")
        note("骗子-燃烧之刃", "甲写的", 61)
        W.Slash("share")
        tick("骗子-燃烧之刃")
        sendTo("乙")
        eq(W.addonOut[1].target, "乙-影之哀伤")
        has(W.prints[#W.prints], "名单已发给 乙-影之哀伤")
        local id = W.addonOut[1].message:match("^S:(%x+):")
        W.prints = {}
        W.Fire("CHAT_MSG_ADDON", "ChatArchive", "R:" .. id .. ":1", "WHISPER", "乙-燃烧之刃", "甲-影之哀伤", 0, 0, "", 0)
        eq(#W.prints, 0, "another realm's 乙 cannot answer")
        W.Fire("CHAT_MSG_ADDON", "ChatArchive", "R:" .. id .. ":1", "WHISPER", "乙-影之哀伤", "甲-影之哀伤", 0, 0, "", 0)
        has(W.prints[#W.prints], "乙-影之哀伤 接受了你分享的名单")

        become("乙")
        W.Deliver()
        eq(offer().title, "甲-影之哀伤 想分享名单给你")
        accept()
        local lines = hover("骗子-燃烧之刃", 61)
        eq(lines[4], "2026-11-20 由 甲-影之哀伤 分享")
    end)
end

out(("%d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
