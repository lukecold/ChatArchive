local _, ns = ...

local L = ns.L
local Store = ns.Store
local Query = {}
ns.Query = Query

local IN_ALIASES = {
    guild = "GUILD", g = "GUILD", officer = "OFFICER", o = "OFFICER",
    party = "PARTY", p = "PARTY", raid = "RAID", r = "RAID",
    instance = "INSTANCE", i = "INSTANCE", whisper = "WHISPER", w = "WHISPER",
    bn = "BN_WHISPER", say = "SAY", s = "SAY", yell = "YELL", y = "YELL",
    emote = "EMOTE", e = "EMOTE", channel = "CHANNEL",
}

local function SplitWords(text)
    local words = {}
    if type(text) == "string" then
        for w in text:gmatch("%S+") do words[#words + 1] = w:lower() end
    end
    return words
end

-- "2026-11-20" -> local midnight of that day, or nil.
function Query.ParseDate(text)
    if type(text) ~= "string" then return nil end
    local y, m, d = text:match("^%s*(%d%d%d%d)%-(%d%d?)%-(%d%d?)%s*$")
    if not y then return nil end
    y, m, d = tonumber(y), tonumber(m), tonumber(d)
    local t = time({ year = y, month = m, day = d, hour = 0, min = 0, sec = 0 })
    local back = t and date("*t", t)
    if not back or back.year ~= y or back.month ~= m or back.day ~= d then return nil end
    return t, y, m, d
end

-- Builds a filter from the fields of the search window. Returns nil and an error for a bad date.
-- `channels` is a set of category keys ("GUILD") and "#<name>" channel keys; nil or empty means all.
function Query.Build(fields)
    local filter = {
        words = SplitWords(fields.text),
        sender = fields.sender and fields.sender:match("^%s*(.-)%s*$"):lower() or "",
        channels = fields.channels,
        recorder = fields.recorder,
        scopes = fields.scopes,
    }
    -- Senders are matched by full name; a realm is typed as chat writes it, without spaces.
    if Store.RealmNames() and filter.sender:find("-", 1, true) then
        filter.sender = filter.sender:gsub("^([^%-]*%-)(.*)$", function(base, realm) return base .. realm:gsub("[%s%-]", "") end)
    end
    if fields.from and fields.from:match("%S") then
        filter.from = Query.ParseDate(fields.from)
        if not filter.from then return nil, L.BAD_DATE end
    end
    if fields.to and fields.to:match("%S") then
        local to, y, m, d = Query.ParseDate(fields.to)
        if not to then return nil, L.BAD_DATE end
        -- Next local midnight minus a second: days around a DST change are not 86400 seconds long.
        filter.to = time({ year = y, month = m, day = d + 1, hour = 0, min = 0, sec = 0 }) - 1
    end
    if filter.channels and next(filter.channels) == nil then filter.channels = nil end
    return filter
end

-- Slash-command syntax: words plus from:, in:, after:, before: tokens.
function Query.ParseCommand(text)
    local fields = { channels = nil }
    local words = {}
    for token in (text or ""):gmatch("%S+") do
        local key, value = token:match("^(%a+):(.+)$")
        key = key and key:lower()
        if key == "from" then
            fields.sender = value
        elseif key == "in" then
            fields.channels = fields.channels or {}
            local cat = IN_ALIASES[value:lower()]
            fields.channels[cat or ("#" .. value)] = true
        elseif key == "after" then
            fields.from = value
        elseif key == "before" then
            fields.to = value
        else
            words[#words + 1] = token
        end
    end
    fields.text = table.concat(words, " ")
    return fields
end

local function PicksChannel(channels)
    for key in pairs(channels) do
        if key:sub(1, 1) == "#" then return true end
    end
    return false
end

-- How many of a gap row's lost lines are in the categories the filter picks. A lost channel line's channel
-- was secret, so it counts toward any channel picked; a gap from before categories were kept, toward all.
local function GapCount(filter, row)
    local counts = row[8]
    if not (filter and filter.channels) or type(counts) ~= "table" then return row[4] end
    local n = 0
    for cat, count in pairs(counts) do
        if filter.channels[cat] or (cat == "CHANNEL" and PicksChannel(filter.channels)) then n = n + count end
    end
    return n
end

local function WhoText(row)
    local who = Store.SpeakerOf(row)
    return who and who:lower() or ""
end

function Query.Matches(filter, i)
    local row = Store.Rows()[i]
    local t = row[1]
    if filter.from and t < filter.from then return false end
    if filter.to and t > filter.to then return false end
    -- A character's view: what it recorded, plus guild and channel lines another character of the
    -- account heard in a guild or channel this one is also in.
    if filter.recorder and row[6] ~= filter.recorder then
        local scope = row[10]
        if not scope or scope == 0 or not (filter.scopes and filter.scopes[scope]) then return false end
    end
    local subtype = row[2]
    if filter.channels then
        local cat = Store.CATEGORY_OF[subtype]
        if cat == "CHANNEL" then
            local name = Store.String(row[5])
            if not filter.channels.CHANNEL and not (name and filter.channels["#" .. name]) then return false end
        elseif cat ~= "GAP" and not filter.channels[cat] then
            return false
        end
    end
    if subtype == "GAP" then
        return #filter.words == 0 and filter.sender == "" and GapCount(filter, row) > 0
    end
    if filter.sender ~= "" and not WhoText(row):find(filter.sender, 1, true) then return false end
    if #filter.words > 0 then
        local text = Store.SearchText(i)
        for _, w in ipairs(filter.words) do
            if not text:find(w, 1, true) then return false end
        end
    end
    return true
end

-- Indices of matching rows, oldest first.
function Query.Run(filter)
    local out = {}
    for i = 1, Store.Count() do
        if Query.Matches(filter, i) then out[#out + 1] = i end
    end
    return out
end

-- Same as Run, spread over frames so a large archive does not stall the client.
local CHUNK = 15000
-- Rows appended meanwhile are included; a prune or clear cancels it (Store.onReset starts a new one).
function Query.RunAsync(filter, onDone)
    local token = {}
    Query.current = token
    local rows = Store.Rows()
    local out, i = {}, 1
    local function Step()
        if Query.current ~= token or Store.Rows() ~= rows then return end
        local stop = math.min(Store.Count(), i + CHUNK - 1)
        for k = i, stop do
            if Query.Matches(filter, k) then out[#out + 1] = k end
        end
        i = stop + 1
        if i > Store.Count() then
            Query.current = nil
            onDone(out)
        else
            C_Timer.After(0, Step)
        end
    end
    Step()
end

function Query.IsRunning() return Query.current ~= nil end

function Query.Cancel() Query.current = nil end

-- Battle.net account ids are session-scoped; map the stored BattleTag back to today's id.
local bnByTag
function Query.RefreshFriends()
    bnByTag = {}
    if not BNGetNumFriends or not C_BattleNet or not C_BattleNet.GetFriendAccountInfo then return end
    local n = BNGetNumFriends() or 0
    for i = 1, n do
        local info = C_BattleNet.GetFriendAccountInfo(i)
        if info and info.battleTag then bnByTag[info.battleTag] = info end
    end
end

local function ColoredName(name, class)
    local display = Ambiguate and Ambiguate(name, "none") or name
    local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if color and color.colorStr then
        return "|c" .. color.colorStr .. display .. "|r"
    end
    return display
end

local function PlayerLink(name, class, bare, guid)
    local text = ColoredName(name, class)
    text = ns.Social.DecorateName(text, name, guid)
    if not bare then text = "[" .. text .. "]" end
    return ns.Social.PlayerLink(name, text, guid)
end

-- `character`: the one the friend was on when the line was recorded. Shown by the BattleTag without its
-- number, as menus name a friend; the link keeps the account name the game whispers to.
local function BNLink(tag, character)
    if not bnByTag then Query.RefreshFriends() end
    local info = tag and bnByTag[tag]
    local short = tag and tag:gsub("#%d+$", "") or L.UNKNOWN_BN
    if info and info.accountName and info.bnetAccountID and GetBNPlayerLink then
        local shown = ns.Social.WithBNetNote(short, info.bnetAccountID, character)
        return GetBNPlayerLink(info.accountName, "[" .. shown .. "]", info.bnetAccountID, 0, "BN_WHISPER", 0)
    end
    if character then short = L.BNET_NOTE:format(short, character) end
    return "[" .. short .. "]"
end

Query.CHANNEL_LINK = "|Haddon:ChatArchive:channel:"

local function Prefix(subtype, link, channel)
    if subtype == "WHISPER_INFORM" or subtype == "BN_WHISPER_INFORM" then
        local fmt = _G["CHAT_" .. subtype .. "_GET"]
        return fmt and fmt:format(link) or L.TO:format(link)
    end
    if Store.CATEGORY_OF[subtype] == "CHANNEL" then
        -- The channel's name filters the archive to that channel when clicked (UI).
        local tag = channel and (Query.CHANNEL_LINK .. channel .. "|h[" .. channel .. "]|h") or ("[" .. L.UNKNOWN_NAME .. "]")
        return L.CHANNEL_LINE:format(tag, link)
    end
    local fmt = _G["CHAT_" .. subtype .. "_GET"]
    if fmt then return fmt:format(link) end
    return L.SPEAKER_LINE:format(link)
end

local function Color(subtype)
    -- A community's lines in the channels' colour: the client gives community chat none of its own.
    if Store.CATEGORY_OF[subtype] == "CHANNEL" then subtype = "CHANNEL" end
    local info = ChatTypeInfo and ChatTypeInfo[subtype]
    if info and info.r then return info.r, info.g, info.b end
    return 1, 1, 1
end

-- The row as a chat-frame line: names and links stay clickable; a gap counts what `filter` picks. Returns
-- text, r, g, b.
function Query.Format(i, filter)
    local row = Store.Rows()[i]
    local stamp = "|cff808080" .. date(L.DATE_TIME, row[1]) .. "|r "
    local subtype = row[2]
    if subtype == "GAP" then
        return stamp .. L.GAP:format(GapCount(filter, row)), 0.6, 0.6, 0.6
    end
    local who = Store.String(row[3])
    local link
    if Store.CATEGORY_OF[subtype] == "BN_WHISPER" then
        link = BNLink(who, Store.String(row[5]))
    elseif who then
        link = PlayerLink(Store.SpeakerOf(row), Store.String(row[7]), subtype == "EMOTE", Store.String(row[9]))
    else
        link = "[" .. L.UNKNOWN_NAME .. "]"
    end
    local text = row[4]
    if C_ChatInfo and C_ChatInfo.ReplaceIconAndGroupExpressions then
        local ok, expanded = pcall(C_ChatInfo.ReplaceIconAndGroupExpressions, text)
        if ok and type(expanded) == "string" then text = expanded end
    end
    if subtype == "EMOTE" then
        return stamp .. link .. " " .. text, Color(subtype)
    end
    return stamp .. Prefix(subtype, link, Store.String(row[5])) .. text, Color(subtype)
end

function Query.CategoryLabel(cat)
    return L["CAT_" .. cat] or cat
end
