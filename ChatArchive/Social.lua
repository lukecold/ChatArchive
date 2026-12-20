local addonName, ns = ...

local L = ns.L
local Store = ns.Store
local Social = {}
ns.Social = Social

local RED = { r = 1, g = 0.2, b = 0.2 }

local function IsSecret(v) return issecretvalue ~= nil and issecretvalue(v) == true end
local function Plain(v) if IsSecret(v) then return nil end return v end

local function Say(text)
    print(L.MESSAGE:format("|cff33ff99" .. L.TITLE .. "|r", text))
end

-- Lists: "black" (blacklist), "good" (good deeds) and "note" (anything else worth remembering) ------
-- An entry is { guid, at, by, notes = { { text, at, by }, ... } }, keyed by the name it was added under.
-- One from a chat line or unit has the GUID of that very player; one added by name has none.

local KINDS = {
    black = { color = "ff2020", icon = "Black", tooltip = "BLACKLIST_TOOLTIP",
        added = "BLACKLIST_ADDED", removed = "BLACKLIST_REMOVED", byName = "BLACKLIST_BY_NAME", empty = "NO_REASON",
        former = "BLACKLIST_FORMER", edited = "BLACKLIST_EDITED" },
    good = { color = "20ff60", icon = "Good", tooltip = "GOOD_TOOLTIP",
        added = "GOOD_ADDED", removed = "GOOD_REMOVED", byName = "GOOD_BY_NAME", empty = "NO_NOTE",
        former = "LIST_FORMER", edited = "GOOD_EDITED" },
    note = { color = "66bbff", icon = "Note", tooltip = "NOTE_TOOLTIP",
        added = "NOTE_ADDED", removed = "NOTE_REMOVED", byName = "NOTE_BY_NAME", empty = "NO_NOTE",
        former = "LIST_FORMER", edited = "NOTE_EDITED" },
}
local KIND_ORDER = { "black", "good", "note" }

local nameOfGUID, keyOfLower = {}, {}

local function Index(kind)
    local index, lower = {}, {}
    for name, entry in pairs(Store.List(kind)) do
        if entry.guid then index[entry.guid] = name end
        lower[name:lower()] = name
    end
    nameOfGUID[kind], keyOfLower[kind] = index, lower
    return index
end

-- The list's key for a name typed in any case: no two players' names differ by case alone.
local function KeyOf(kind, name)
    if type(name) ~= "string" then return nil end
    if not nameOfGUID[kind] then Index(kind) end
    if Store.List(kind)[name] then return name end
    return keyOfLower[kind][name:lower()]
end

local function IsPlayerGUID(guid) return type(guid) == "string" and guid:sub(1, 7) == "Player-" end

-- The key and entry for a player on a list. A GUID decides when the entry has one: renamed, it is still
-- them; someone else now using the name is not. An entry added by name matches that name, whoever holds it.
function Social.Lookup(kind, name, guid)
    local list = Store.List(kind)
    local index = nameOfGUID[kind] or Index(kind)
    guid, name = Plain(guid), Store.FullName(Plain(name))
    if IsPlayerGUID(guid) and index[guid] then
        local key = index[guid]
        return key, list[key]
    end
    local key = KeyOf(kind, name)
    if key then
        local entry = list[key]
        if entry.guid and IsPlayerGUID(guid) and guid ~= entry.guid then return nil end
        return key, entry
    end
    return nil
end

local function GroupUnits()
    local units = {}
    if IsInRaid and IsInRaid() then
        for i = 1, GetNumGroupMembers() do units[#units + 1] = "raid" .. i end
    else
        for i = 1, (GetNumSubgroupMembers and GetNumSubgroupMembers() or 0) do units[#units + 1] = "party" .. i end
    end
    return units
end

local function Friends()
    local list = {}
    if C_FriendList and C_FriendList.GetNumFriends and C_FriendList.GetFriendInfoByIndex then
        for i = 1, C_FriendList.GetNumFriends() or 0 do
            local info = C_FriendList.GetFriendInfoByIndex(i)
            if info and type(info.name) == "string" and info.name ~= "" then list[#list + 1] = info end
        end
    end
    return list
end

-- Names offered while typing: everyone in the archive, friends and the current group.
function Social.KnownNames()
    local set = {}
    for _, name in ipairs(Store.Senders()) do set[name] = true end
    for _, info in ipairs(Friends()) do set[info.name] = true end
    for _, unit in ipairs(GroupUnits()) do
        local _, name = Store.UnitIdentity(unit)
        if name then set[name] = true end
    end
    set[Store.PlayerName() or ""] = nil
    local list = {}
    for name in pairs(set) do list[#list + 1] = name end
    table.sort(list)
    return list
end

local function Changed(kind)
    nameOfGUID[kind] = nil
    if Social.onChange then Social.onChange(kind) end
end

-- Non-empty lines of a text, trimmed: one note each.
local function Lines(text)
    local lines = {}
    if type(text) ~= "string" then return lines end
    for line in (text .. "\n"):gmatch("(.-)\r?\n") do
        line = line:match("^%s*(.-)%s*$")
        if line ~= "" then lines[#lines + 1] = line end
    end
    return lines
end
Social.Lines = Lines

-- Adds notes (a text, one note per line): to the player's entry when they have one, else to a new
-- entry. Only a GUID taken from the very player clicked on is kept.
function Social.Add(kind, name, guid, text)
    guid = Plain(guid)
    local list = Store.List(kind)
    local key, entry = Social.Lookup(kind, name, guid)
    if not entry then
        key = Store.FullName(name)
        entry = { at = time(), guid = guid, by = Store.PlayerName(), notes = {} }
        list[key] = entry
    end
    for _, line in ipairs(Lines(text)) do
        table.insert(entry.notes, { text = line, at = time(), by = Store.PlayerName() })
    end
    Say(L[KINDS[kind].added]:format(key))
    if not entry.guid then
        Say(L[KINDS[kind].byName])
        if not entry.class then Social.AskWho(key) end
    end
    Changed(kind)
end

-- Replaces an entry's notes with the lines of an edited text (newest first, as the dialog lists them).
-- A line still reading as a note did is that note. When as many notes went as lines came, each line in
-- their place changed that note: it keeps who wrote it and when, and records who changed it and when.
-- Otherwise a changed or new line is a new note, today's, by the character logged in.
function Social.SetNotes(kind, key, text)
    local entry = Store.List(kind)[key]
    if not entry then return end
    local old = {}
    for i = #entry.notes, 1, -1 do old[#old + 1] = entry.notes[i] end
    local lines, kept, used = Lines(text), {}, {}
    for i, line in ipairs(lines) do
        for _, note in ipairs(old) do
            if not used[note] and note.text == line then
                used[note], kept[i] = true, note
                break
            end
        end
    end
    local gone, came = {}, {}
    for _, note in ipairs(old) do if not used[note] then gone[#gone + 1] = note end end
    for i in ipairs(lines) do if not kept[i] then came[#came + 1] = i end end
    local now, me = time(), Store.PlayerName()
    if #gone == #came then
        -- The same table, changed: a share window's ticks stay on it.
        for j, i in ipairs(came) do
            local note = gone[j]
            note.text, note.edited, note.editedBy = lines[i], now, me
            kept[i] = note
        end
        gone = {}
    end
    if #came > 0 or #gone > 0 then entry.changed = now end
    local notes = {}
    for i, line in ipairs(lines) do
        notes[#notes + 1] = kept[i] or { text = line, at = now, by = me }
    end
    -- Oldest first, as notes are kept; the order of the lines does not matter.
    for i, note in ipairs(notes) do note.order = i end
    table.sort(notes, function(a, b)
        if a.at ~= b.at then return a.at < b.at end
        return a.order > b.order
    end)
    for _, note in ipairs(notes) do note.order = nil end
    entry.notes = notes
    Say(L[KINDS[kind].edited]:format(key))
    Changed(kind)
end

function Social.Remove(kind, key)
    Store.List(kind)[key] = nil
    Say(L[KINDS[kind].removed]:format(key))
    Changed(kind)
end

-- Characters (not bytes) in a UTF-8 text.
function Social.Length(text)
    local _, count = text:gsub("[%z\1-\127\194-\244][\128-\191]*", "")
    return count
end

-- Text received from another player, made inert: no colour codes, links, textures or tokens; nil when
-- empty or over `maxChars`. Raw text over `maxBytes` is refused before any pattern runs on it, since
-- the patterns are slow on long strings.
function Social.CleanText(text, maxChars, maxBytes)
    if type(text) ~= "string" or #text > maxBytes then return nil end
    text = text:gsub("|H.-|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn.-:", ""):gsub("|r", "")
        :gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|K.-|k", ""):gsub("|n", " "):gsub("|", "")
        :gsub("%c", " "):match("^%s*(.-)%s*$")
    if text == "" or Social.Length(text) > maxChars then return nil end
    return text
end

-- How a note's text compares across players: as it reads after cleaning, which is how it travels.
local function SameText(text)
    return Social.CleanText(text, math.huge, math.huge) or text
end

-- When the account last changed an entry: a note of its own written, any note changed, or one removed.
-- Notes another player shares are theirs, not a change.
local function LastChange(entry)
    local last = entry.changed or 0
    for _, note in ipairs(entry.notes or {}) do
        last = math.max(last, note.edited or 0, not note.via and note.at or 0)
    end
    return last
end

-- When the entry was added and by which character, or for a shared one when it came and who sent it;
-- then when the account last changed it.
function Social.EntryByText(entry, dateFormat)
    local day = date(dateFormat, entry.at or 0)
    local text
    if entry.via then
        text = L.ENTRY_SHARED:format(day, entry.via)
    else
        text = L.BLACKLIST_SINCE:format(day, entry.by or L.UNKNOWN_NAME)
    end
    local last = LastChange(entry)
    if last > (entry.at or 0) then text = text .. L.ENTRY_CHANGED_SUFFIX:format(date(dateFormat, last)) end
    return text
end

-- The locale key of a list's name ("TAB_BLACK").
function Social.KindTab(kind)
    return "TAB_" .. kind:upper()
end

-- Who wrote a note and when, with who passed it on for a shared note: "2026-11-21, by Lani" on
-- tooltips, compact "11-21 Lani" on the lists page and in the share window.
-- When a note was written and by which character, or for a shared one when it came and who sent it;
-- then when one of the account's characters changed it, named unless it wrote the note.
function Social.NoteByText(note, dateFormat, compact)
    local day = date(dateFormat, note.at)
    local text
    if note.via then
        text = (compact and L.LIST_SHARED or L.NOTE_SHARED):format(day, note.via)
    else
        text = (compact and L.LIST_WHO or L.NOTE_WHO):format(day, note.by or L.UNKNOWN_NAME)
    end
    if note.edited then
        local changed, editor = date(dateFormat, note.edited), note.editedBy or L.UNKNOWN_NAME
        if not note.via and editor == note.by then
            text = text .. (compact and L.LIST_EDIT_SUFFIX or L.NOTE_EDIT_SUFFIX):format(changed)
        else
            text = text .. (compact and L.LIST_EDIT_BY_SUFFIX or L.NOTE_EDIT_BY_SUFFIX):format(changed, editor)
        end
    end
    return text
end

-- Merges entries another player shared (Share.lua checked every field). Only their text is taken: each
-- new entry and note is dated today and credited to the sender, whom the server names, so no one can pass
-- a note off as someone else's. A note whose text is already held is skipped, so a note passed around
-- comes back once.
function Social.Import(entries, sender)
    local counts = { entries = 0, notes = 0 }
    local changed = {}
    local now = time()
    for _, incoming in ipairs(entries) do
        local kind = incoming.kind
        local list = Store.List(kind)
        local name = Store.FullName(incoming.name)
        local key, entry = Social.Lookup(kind, name, incoming.guid)
        if not entry and not KeyOf(kind, name) then
            key = name
            entry = { at = now, guid = incoming.guid, via = sender, notes = {} }
            list[key] = entry
            -- Later entries of this import look this one up by GUID too.
            nameOfGUID[kind] = nil
            counts.entries = counts.entries + 1
        end
        -- No entry here means the name is held for another GUID: it changed hands, and entries are keyed
        -- by name, so this one is left out.
        if entry then
            local held = {}
            for _, note in ipairs(entry.notes) do held[SameText(note.text)] = true end
            for _, note in ipairs(incoming.notes) do
                local text = SameText(note.text)
                if not held[text] then
                    held[text] = true
                    table.insert(entry.notes, { text = note.text, at = now, via = sender })
                    counts.notes = counts.notes + 1
                end
            end
            -- Stable: notes written in the same second keep their order.
            for i, note in ipairs(entry.notes) do note.order = i end
            table.sort(entry.notes, function(a, b)
                if a.at ~= b.at then return a.at < b.at end
                return a.order < b.order
            end)
            for _, note in ipairs(entry.notes) do note.order = nil end
            changed[kind] = true
        end
    end
    for kind in pairs(changed) do Changed(kind) end
    return counts
end

-- Entries newest first, as { name, entry }.
-- The player's race and class as the client names them, and the class file; nil while it does not know
-- the GUID.
local function RaceClassOf(guid)
    if not IsPlayerGUID(guid) or not GetPlayerInfoByGUID then return nil end
    local ok, class, classFile, race = pcall(GetPlayerInfoByGUID, guid)
    if not ok or IsSecret(class) or IsSecret(classFile) or IsSecret(race) then return nil end
    if type(class) ~= "string" or class == "" then return nil end
    return type(race) == "string" and race ~= "" and race or nil, class, type(classFile) == "string" and classFile or nil
end

-- Kept on the entry once known, so it still shows when the client no longer knows the player.
local function Describe(entry)
    if entry.class or not entry.guid then return end
    entry.race, entry.class, entry.classFile = RaceClassOf(entry.guid)
end

-- "Human Warrior" in the class colour, or nil when not known (an entry added by name has no GUID to ask).
function Social.RaceClassText(entry)
    Describe(entry)
    if not entry.class then return nil end
    local text = entry.race and L.RACE_CLASS:format(entry.race, entry.class) or entry.class
    local color = entry.classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[entry.classFile]
    if color and color.colorStr then text = "|c" .. color.colorStr .. text .. "|r" end
    return text
end

-- An entry without a GUID has its race and class asked of /who, which the client allows only on a click
-- or key press: so only from one. Its answer names no GUID; the entry stays by name.
local asked = {}   -- names asked about, until the answer naming them

local function WhoName(name)
    if not Store.RealmNames() then return (name:gsub("[%s%-]", "")) end
    return Store.FullName(name)
end

function Social.AskWho(name)
    if type(name) ~= "string" or not C_FriendList or not C_FriendList.SendWho or not WHO_TAG_EXACT then return end
    local query = name
    if C_NameUtil and C_NameUtil.ReplaceSurnameSeparatorWithLinkSeparator then
        local ok, joined = pcall(C_NameUtil.ReplaceSurnameSeparatorWithLinkSeparator, name)
        if ok and type(joined) == "string" then query = joined end
    end
    asked[WhoName(name)] = name
    pcall(C_FriendList.SendWho, WHO_TAG_EXACT .. query, Enum.SocialWhoOrigin and Enum.SocialWhoOrigin.Item)
end

local function TakeWho()
    if not next(asked) or not C_FriendList or not C_FriendList.GetNumWhoResults then return end
    for i = 1, C_FriendList.GetNumWhoResults() or 0 do
        local info = C_FriendList.GetWhoInfo(i)
        local key = info and type(info.fullName) == "string" and not IsSecret(info.fullName) and WhoName(info.fullName)
        local name = key and asked[key]
        if name and type(info.classStr) == "string" then
            asked[key] = nil
            for _, kind in ipairs(KIND_ORDER) do
                local entry = Store.List(kind)[KeyOf(kind, name) or ""]
                if entry and not entry.guid and not entry.class then
                    entry.race, entry.class = info.raceStr, info.classStr
                    entry.classFile = type(info.filename) == "string" and info.filename or nil
                    Changed(kind)
                end
            end
        end
    end
end

function Social.Entries(kind)
    local list = {}
    for name, entry in pairs(Store.List(kind)) do list[#list + 1] = { name = name, entry = entry } end
    table.sort(list, function(a, b) return (a.entry.at or 0) > (b.entry.at or 0) end)
    return list
end

-- The latest note, or the list's word for none.
local function Latest(kind, entry)
    local note = entry.notes and entry.notes[#entry.notes]
    return note and note.text or L[KINDS[kind].empty]
end
Social.Latest = Latest

-- The name the player was added under, when they have been renamed since (matched by GUID).
local function FormerName(key, current)
    current = Store.FullName(current)
    if type(current) ~= "string" or current == "" or current:lower() == key:lower() then return nil end
    -- An invite can carry the first name alone.
    if key:sub(1, #current + 1) == current .. " " then return nil end
    return key
end

-- How to name a listed player now: the current name, plus the old one after a rename.
local function DisplayName(key, current)
    local former = FormerName(key, current)
    return former and L.RENAMED_NAME:format(current, former) or key
end

function Social.IconFile(kind) return "Interface\\AddOns\\" .. addonName .. "\\Media\\" .. KINDS[kind].icon end

-- Inline at the text's height: a black cross for the blacklist, a green thumbs-up for good deeds.
local function Icon(kind)
    return "|T" .. Social.IconFile(kind) .. ":0|t"
end

-- The lists a player is on, in the order their marks show.
function Social.ListsOf(name, guid)
    local kinds = {}
    if Store.IsOwnCharacter(name, guid) then return kinds end
    for _, kind in ipairs(KIND_ORDER) do
        local _, entry = Social.Lookup(kind, name, guid)
        if entry then kinds[#kinds + 1] = kind end
    end
    return kinds
end

-- The marks after a sender's name, with the old name after a rename; nil when on neither list.
-- Nothing for the account's own characters: an entry someone shared about them is listed, not shown.
function Social.Mark(name, guid)
    if Store.IsOwnCharacter(name, guid) then return nil end
    local marks = {}
    for _, kind in ipairs(KIND_ORDER) do
        local key, entry = Social.Lookup(kind, name, guid)
        if entry then
            local former = FormerName(key, name)
            local mark = Icon(kind)
            if former then mark = mark .. "|cff" .. KINDS[kind].color .. L.FORMER_MARK:format(former) .. "|r" end
            marks[#marks + 1] = mark
        end
    end
    if #marks == 0 then return nil end
    return table.concat(marks, " ")
end

local TOOLTIP_NOTES = 5

-- Fills a tooltip already owned by the caller; false when the player is on neither list.
function Social.AddTooltipLines(tooltip, name, guid)
    local any = false
    for _, kind in ipairs(KIND_ORDER) do
        local key, entry = Social.Lookup(kind, name, guid)
        if entry then
            any = true
            local hex = KINDS[kind].color
            tooltip:AddLine(L[KINDS[kind].tooltip], tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255)
            local former = FormerName(key, name)
            if former then tooltip:AddLine(L[KINDS[kind].former]:format(former), 1, 0.82, 0) end
            local notes = entry.notes or {}
            if #notes == 0 then
                tooltip:AddLine(L[KINDS[kind].empty], 1, 1, 1, true)
                tooltip:AddLine(Social.EntryByText(entry, L.DATE), 0.6, 0.6, 0.6)
            end
            -- Newest first, each with the day and which of the account's characters wrote it.
            for i = #notes, math.max(1, #notes - TOOLTIP_NOTES + 1), -1 do
                tooltip:AddLine(notes[i].text, 1, 1, 1, true)
                tooltip:AddLine(Social.NoteByText(notes[i], L.DATE), 0.6, 0.6, 0.6)
            end
        end
    end
    return any
end

-- The GUID a "player:Name:lineID:chatType:chatTarget" link points at: ChatArchive's own links carry it
-- as chatTarget; the chat frame's are resolved through their chat line.
function Social.ParsePlayerLink(link)
    if type(link) ~= "string" or IsSecret(link) then return nil end
    local name, lineID, _, target = link:match("^player:([^:]+):?([^:]*):?([^:]*):?([^:]*)")
    if not name then return nil end
    if IsPlayerGUID(target) then return name, target end
    return name, Social.GUIDOfLine(lineID)
end

-- The ChatArchive link to a player, carrying the GUID when known.
function Social.PlayerLink(name, text, guid)
    if IsPlayerGUID(guid) then return "|Hplayer:" .. name .. ":0:0:" .. guid .. "|h" .. text .. "|h" end
    if GetPlayerLink then return GetPlayerLink(name, text) end
    return "|Hplayer:" .. name .. "|h" .. text .. "|h"
end

local function GUIDOfLine(lineID)
    lineID = tonumber(Plain(lineID))
    if not lineID or lineID <= 0 or not C_ChatInfo or not C_ChatInfo.GetChatLineSenderGUID then return nil end
    local ok, guid = pcall(C_ChatInfo.GetChatLineSenderGUID, lineID)
    return ok and Plain(guid) or nil
end
Social.GUIDOfLine = GUIDOfLine

-- The GUID that last spoke under each name this session, for a chat menu whose line the client no longer
-- answers for.
local lastGUID = {}

-- Friends ----------------------------------------------------------------------------------------

-- Marked in the colours the friends list gives their names.
local FRIEND_KINDS = {
    bnet = { icon = "BNetFriend", color = "FRIENDS_BNET_NAME_COLOR" },
    wow = { icon = "Friend", color = "FRIENDS_WOW_NAME_COLOR" },
}

local function Text(v)
    v = Plain(v)
    return type(v) == "string" and v ~= "" and v or nil
end

local function Remember(guid, account)
    local tag = account and Text(account.battleTag)
    if tag and IsPlayerGUID(guid) then Store.BNetCharacters()[guid] = tag end
end

-- A friend's account by BattleTag, which stays while the account id is the session's; the friends list is
-- read again after it changes, noting the character each friend is on.
local accountIDs, friendIDs   -- BattleTag -> account id, account id -> true
local function ReadFriends()
    if accountIDs then return end
    accountIDs, friendIDs = {}, {}
    for i = 1, BNGetNumFriends and C_BattleNet and C_BattleNet.GetFriendAccountInfo and BNGetNumFriends() or 0 do
        local account = C_BattleNet.GetFriendAccountInfo(i)
        local t = account and Text(account.battleTag)
        if t then
            accountIDs[t], friendIDs[account.bnetAccountID] = account.bnetAccountID, true
            local game = account.gameAccountInfo
            if game and game.clientProgram == "WoW" then Remember(Plain(game.playerGuid), account) end
        end
    end
end

local function AccountOfTag(tag)
    ReadFriends()
    local id = accountIDs[tag]
    return id and C_BattleNet.GetAccountInfoByID(id)
end
function Social.FriendsChanged() accountIDs, friendIDs = nil, nil end

-- A Battle.net friend's account from GetAccountInfoByGUID's record: only an account on the friends list counts,
-- by its own record.
local function FriendAccount(account)
    local id = account and Plain(account.bnetAccountID)
    if type(id) ~= "number" then return nil end
    ReadFriends()
    return friendIDs[id] and C_BattleNet.GetAccountInfoByID(id) or nil
end

-- A friend in this game only (Forever and retail add friends by character name this way): a Battle.net record
-- with no BattleTag, named after the character, which the friends list shows apart (FriendsListUtil.IsTitleFriend).
local function IsTitleFriend(account)
    local levels = Enum and Enum.BattleNetFriendLevel
    return account ~= nil and levels ~= nil and Plain(account.friendLevel) == levels.Title and Plain(account.isFriend) ~= false
end

-- A Battle.net friend as the friends list knows them: the BattleTag without its number, else the name the
-- client gives the account.
local function TagName(account)
    local tag = Text(account.battleTag)
    if not tag then return Text(account.accountName) or L.UNKNOWN_NAME end
    if BNet_GetTruncatedBattleTag then return BNet_GetTruncatedBattleTag(tag) end
    return (tag:gsub("#%d+$", ""))
end

-- "bnet" and the Battle.net account when a Battle.net friend plays this character or was seen playing it,
-- else "wow" when it is a friend in this game only (with that account) or on the friends list, else nil: the
-- game's own order (SocialQueueUtil_GetRelationshipInfo).
function Social.FriendOf(name, guid)
    guid = Plain(guid)
    if not IsPlayerGUID(guid) or Store.IsOwnCharacter(Plain(name), guid) then return nil end
    -- The record by GUID may not say which kind of friend it is; the friends list's record of the account does.
    local record = C_BattleNet and C_BattleNet.GetAccountInfoByGUID and C_BattleNet.GetAccountInfoByGUID(guid)
    local account = FriendAccount(record)
    if account then Remember(guid, account) end
    account = account or (IsTitleFriend(record) and record)
    if not account then
        local tag = Store.BNetCharacters()[guid]
        account = tag and AccountOfTag(tag)
    end
    if account then return IsTitleFriend(account) and "wow" or "bnet", account end
    if not (C_FriendList and C_FriendList.IsFriend) then return nil end
    if C_FriendList.IsLegacyFriendSystemEnabled and not C_FriendList.IsLegacyFriendSystemEnabled() then return nil end
    if C_FriendList.IsFriend(guid) then return "wow" end
    return nil
end

function Social.FriendMark(name, guid)
    local kind = Social.FriendOf(name, guid)
    if not kind then return nil end
    return "|TInterface\\AddOns\\" .. addonName .. "\\Media\\" .. FRIEND_KINDS[kind].icon .. ":0|t"
end

local function FriendListEntry(guid)
    for i = 1, C_FriendList.GetNumFriends and C_FriendList.GetNumFriends() or 0 do
        local info = C_FriendList.GetFriendInfoByIndex(i)
        if info and info.guid == guid then return info end
    end
end

-- A Battle.net name with what tells that friend apart: `character`, the one an archived line recorded them
-- on (true for a line arriving: the one they are on now), then the note kept on them: "Name (Character, note)".
function Social.WithBNetNote(name, bnetAccountID, character)
    if type(bnetAccountID) ~= "number" or not (C_BattleNet and C_BattleNet.GetAccountInfoByID) then return name end
    local account = C_BattleNet.GetAccountInfoByID(bnetAccountID)
    if not account then return name end
    if character == true then
        character = Store.PlayingCharacter(account)
        if character then Remember(Plain(account.gameAccountInfo.playerGuid), account) end
    end
    local parts = { character }
    parts[#parts + 1] = Text(account.note)
    if #parts == 0 then return name end
    return L.BNET_NOTE:format(name, table.concat(parts, L.SEPARATOR))
end

-- Who a friend is, as lines { text, r, g, b }: the Battle.net account by its BattleTag (or "Friend" for a
-- friend in this game only) and the character it is on when that is another (or the account is all that is
-- known), the level and zone of the character they are on, and the note kept on them.
local function FriendLines(kind, account, guid)
    local color = _G[FRIEND_KINDS[kind].color]
    local r, g, b
    if color and color.GetRGB then r, g, b = color:GetRGB() end
    local lines, level, area, note = {}, nil, nil, nil
    if account then
        lines[1] = { kind == "bnet" and L.FRIEND_BNET:format(TagName(account)) or L.FRIEND_WOW, r, g, b }
        local game = account.gameAccountInfo or {}
        local here = guid ~= nil and Plain(game.playerGuid) == guid
        local playing = Store.PlayingCharacter(account)
        if playing and not here then lines[#lines + 1] = { L.FRIEND_PLAYING:format(playing), 1, 1, 1 } end
        if here or (not guid and playing) then level, area = game.characterLevel, Text(game.areaName) end
        note = Text(account.note)
    else
        lines[1] = { L.FRIEND_WOW, r, g, b }
        local info = FriendListEntry(guid) or {}
        level, area, note = info.level, Text(info.area), Text(info.notes)
    end
    level = type(Plain(level)) == "number" and level > 0 and level or nil
    if level and area then
        lines[#lines + 1] = { L.FRIEND_LEVEL_AREA:format(level, area), 1, 1, 1 }
    elseif level then
        lines[#lines + 1] = { L.FRIEND_LEVEL:format(level), 1, 1, 1 }
    end
    if note then lines[#lines + 1] = { L.FRIEND_NOTE:format(note), 1, 1, 1 } end
    return lines
end

local function AddFriendLines(tooltip, kind, account, guid)
    for _, line in ipairs(FriendLines(kind, account, guid)) do tooltip:AddLine(line[1], line[2], line[3], line[4], true) end
end

-- A Battle.net name ("BNplayer:Name:accountID:...") hovered in a chat frame or the archive.
local function ShowAccountTooltip(owner, link)
    local id = tonumber(link:match("^BNplayer:[^:]*:(%d+)"))
    local account = id and C_BattleNet and C_BattleNet.GetAccountInfoByID and C_BattleNet.GetAccountInfoByID(id)
    if not account then return end
    GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
    GameTooltip:ClearLines()
    AddFriendLines(GameTooltip, IsTitleFriend(account) and "wow" or "bnet", account)
    GameTooltip:Show()
    Social.tooltipShown = true
end

-- A "player:Name:lineID:..." or Battle.net name link hovered in a chat frame or the archive.
function Social.ShowLinkTooltip(owner, link)
    if type(link) == "string" and not IsSecret(link) and link:find("^BNplayer:") then return ShowAccountTooltip(owner, link) end
    local name, guid = Social.ParsePlayerLink(link)
    if not name then return end
    local friend, account = Social.FriendOf(name, guid)
    -- Other players' links leave the tooltip to whoever else may be using it.
    if not Social.Mark(name, guid) and not friend then return end
    GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
    GameTooltip:ClearLines()
    local described
    for _, kind in ipairs(KIND_ORDER) do
        local _, entry = Social.Lookup(kind, name, guid)
        described = described or (entry and Social.RaceClassText(entry))
    end
    described = described or Social.RaceClassText({ guid = Plain(guid) })
    GameTooltip:AddLine(described and L.NAME_RACE_CLASS:format(name, described) or name)
    if friend then AddFriendLines(GameTooltip, friend, account, Plain(guid)) end
    Social.AddTooltipLines(GameTooltip, name, guid)
    GameTooltip:Show()
    Social.tooltipShown = true
end

function Social.HideLinkTooltip()
    if Social.tooltipShown then
        Social.tooltipShown = false
        GameTooltip:Hide()
    end
end

-- Chat sender names: list marks ------------------------------------------------------------------

-- The decorated name the chat frame shows ("Name" in class colour), with the list marks and the friend
-- mark. Same text whether it ends up in the chat frame or the archive.
function Social.DecorateName(display, name, guid)
    local mark, friend = Social.Mark(name, guid), Social.FriendMark(name, guid)
    if mark then display = display .. " " .. mark end
    if friend then display = display .. " " .. friend end
    return display
end

-- ChatFrameUtil.AddSenderNameFilter's callback: (event, decoratedName, text, sender, language,
-- channelName, playerName2, flags, zoneChannelID, channelIndex, channelBaseName, languageID, lineID, guid,
-- bnSenderID). Blizzard runs it through securecallfunction and skips it under chat lockdown.
local BNET_WHISPERS = { CHAT_MSG_BN_WHISPER = true, CHAT_MSG_BN_WHISPER_INFORM = true }
local function SenderNameFilter(event, decorated, _, sender, _, _, _, _, _, _, _, _, _, guid, bnSenderID)
    if IsSecret(decorated) or IsSecret(sender) or IsSecret(guid) or IsSecret(bnSenderID) then return nil end
    if IsPlayerGUID(guid) and type(sender) == "string" and sender ~= "" then lastGUID[Store.FullName(sender)] = guid end
    local out
    if BNET_WHISPERS[event] then
        out = Social.WithBNetNote(decorated, bnSenderID, true)
    else
        out = Social.DecorateName(decorated, sender, guid)
    end
    if out == decorated then return nil end
    return out
end

-- Group warnings ----------------------------------------------------------------------------------

-- Blizzard's raid-warning frame is not used: writing to it from addon code would taint its message
-- counter, which its own code then reads for every /rw, secret ones in encounters included.
local warning

local function ShowWarning(text)
    if not warning then
        warning = CreateFrame("Frame", "ChatArchiveWarningFrame", UIParent)
        warning:SetSize(900, 60)
        warning:SetPoint("TOP", 0, -200)
        warning:SetFrameStrata("HIGH")
        warning.Text = warning:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
        warning.Text:SetAllPoints()
        warning.Text:SetTextColor(RED.r, RED.g, RED.b)
        warning.Fade = warning:CreateAnimationGroup()
        local fade = warning.Fade:CreateAnimation("Alpha")
        fade:SetFromAlpha(1)
        fade:SetToAlpha(0)
        fade:SetStartDelay(6)
        fade:SetDuration(2)
        warning.Fade:SetScript("OnFinished", function() warning:Hide() end)
    end
    warning.Text:SetText(text)
    warning.Fade:Stop()
    warning:SetAlpha(1)
    warning:Show()
    warning.Fade:Play()
end

local function Warn(fmt, key, current, entry)
    local text = fmt:format(DisplayName(key, current), Latest("black", entry))
    ShowWarning(text)
    if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then PlaySound(SOUNDKIT.RAID_WARNING) end
    Say("|cffff2020" .. text .. "|r")
end

-- Blacklisted players already announced in the current group, so each is announced once per stay.
local announced = {}

function Social.CheckGroup()
    local present = {}
    local me = Store.UnitIdentity("player")
    for _, unit in ipairs(GroupUnits()) do
        local guid, name = Store.UnitIdentity(unit)
        if guid and guid ~= me then
            local key, entry = Social.Lookup("black", name, guid)
            if entry then
                present[guid] = true
                if not announced[guid] then Warn(L.BLACK_IN_GROUP, key, name, entry) end
            end
        end
    end
    announced = present
end

-- Right-click menu -------------------------------------------------------------------------------

local MENU_TAGS = {
    "MENU_UNIT_FRIEND", "MENU_UNIT_FRIEND_OFFLINE", "MENU_UNIT_PLAYER", "MENU_UNIT_ENEMY_PLAYER",
    "MENU_UNIT_PARTY", "MENU_UNIT_RAID_PLAYER", "MENU_UNIT_RAID",
    -- The guild's and a community's member lists (a Battle.net community's members are accounts).
    "MENU_UNIT_COMMUNITIES_GUILD_MEMBER", "MENU_UNIT_COMMUNITIES_WOW_MEMBER",
}

-- The menu splits the name in two: on Forever a unit's first name and surname (a chat link's name stays
-- whole), on realm clients the name and realm.
local function MenuTarget(contextData)
    local name = Store.FullName(Store.JoinName(contextData.name, contextData.surname or contextData.server))
    local guid
    if contextData.unit then
        guid = Store.UnitIdentity(contextData.unit)
    else
        guid = Plain(contextData.guid) or GUIDOfLine(contextData.lineID)
    end
    if type(name) ~= "string" or name == "" or name == Store.PlayerName() then return nil end
    if not guid and contextData.lineID then guid = lastGUID[name] end
    return name, guid
end

-- The dialog that takes a reason, deed or note: a multi-line box, since a note can run long.
local DIALOG_TEXT = {
    black = { title = "BLACKLIST_TITLE", edit = "BLACKLIST_EDIT_TITLE", hint = "BLACKLIST_REASON_HINT" },
    good = { title = "GOOD_TITLE", edit = "GOOD_EDIT_TITLE", hint = "GOOD_TEXT_HINT" },
    note = { title = "NOTE_TITLE", edit = "NOTE_EDIT_TITLE", hint = "NOTE_TEXT_HINT" },
}
local DIALOG_WIDTH, DIALOG_HEIGHT, MAX_LETTERS = 460, 280, 500
local dialog
local pending = {}   -- kind, name, guid of the entry the open dialog is for; key when editing one

local function BuildDialog()
    dialog = CreateFrame("Frame", "ChatArchiveNoteDialog", UIParent, "ButtonFrameTemplate")
    if ButtonFrameTemplate_HidePortrait then ButtonFrameTemplate_HidePortrait(dialog) end
    if dialog.Inset then dialog.Inset:Hide() end
    dialog:SetSize(DIALOG_WIDTH, DIALOG_HEIGHT)
    dialog:SetPoint("CENTER", 0, 80)
    dialog:SetFrameStrata("DIALOG")
    dialog:SetToplevel(true)
    dialog:SetMovable(true)
    dialog:EnableMouse(true)
    dialog:RegisterForDrag("LeftButton")
    dialog:SetScript("OnDragStart", dialog.StartMoving)
    dialog:SetScript("OnDragStop", dialog.StopMovingOrSizing)
    dialog:SetClampedToScreen(true)
    tinsert(UISpecialFrames, "ChatArchiveNoteDialog")

    dialog.Warning = dialog:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    dialog.Warning:SetPoint("TOPLEFT", 20, -32)
    dialog.Warning:SetPoint("RIGHT", -20, 0)
    dialog.Warning:SetJustifyH("LEFT")
    dialog.Warning:SetTextColor(1, 0.6, 0.2)

    local scroll = CreateFrame("ScrollFrame", nil, dialog, "InputScrollFrameTemplate")
    scroll:SetPoint("BOTTOMLEFT", 24, 48)
    scroll:SetPoint("BOTTOMRIGHT", -34, 48)
    scroll:SetHeight(DIALOG_HEIGHT - 48 - 96)
    -- The template sizes its edit box when created, before this frame has a width.
    scroll.EditBox:SetWidth(DIALOG_WIDTH - 58 - 18)
    scroll.EditBox.Instructions:SetWidth(DIALOG_WIDTH - 58)
    scroll.EditBox:SetFontObject(ChatFontNormal)
    scroll.EditBox:SetMaxLetters(MAX_LETTERS)
    dialog.Edit = scroll.EditBox

    local cancel = CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
    cancel:SetSize(96, 22)
    cancel:SetPoint("BOTTOMRIGHT", -18, 16)
    cancel:SetText(L.CANCEL)
    cancel:SetScript("OnClick", function() dialog:Hide() end)
    local accept = CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
    accept:SetSize(96, 22)
    accept:SetPoint("RIGHT", cancel, "LEFT", -8, 0)
    accept:SetText(L.ACCEPT)
    dialog.Accept, dialog.Cancel = accept, cancel

    -- An existing entry opens for editing: its notes, newest first, one per line.
    function dialog:Open(kind, name, guid)
        local key, entry = Social.Lookup(kind, name, guid)
        pending.kind, pending.name, pending.guid, pending.key = kind, name, guid, entry and key or nil
        local texts = DIALOG_TEXT[kind]
        if self.SetTitle then self:SetTitle(L[entry and texts.edit or texts.title]:format(name)) end
        self.Warning:SetText((entry or guid) and "" or L[KINDS[kind].byName])
        self.Edit.Instructions:SetText(L[texts.hint] .. L.EDIT_HINT)
        local lines = {}
        if entry then
            for i = #entry.notes, 1, -1 do lines[#lines + 1] = entry.notes[i].text end
        end
        self.Edit:SetText(table.concat(lines, "\n"))
        self:Show()
        self.Edit:SetFocus()
    end

    function dialog:Save()
        local text = self.Edit:GetText() or ""
        if pending.key then
            Social.SetNotes(pending.kind, pending.key, text)
        else
            Social.Add(pending.kind, pending.name, pending.guid, text)
        end
        self:Hide()
    end

    accept:SetScript("OnClick", function() dialog:Save() end)
    -- With a handler set, the client no longer breaks the line itself.
    dialog.Edit:SetScript("OnEnterPressed", function(edit)
        if IsControlKeyDown() then dialog:Save() else edit:Insert("\n") end
    end)
    dialog.Edit:SetScript("OnEscapePressed", function() dialog:Hide() end)
    dialog:Hide()
    ns.UI.Skin(dialog)
end

local function ShowPrompt(kind, name, guid)
    if not dialog then BuildDialog() end
    local entry = Store.List(kind)[name]
    if entry and not entry.guid and not entry.class then Social.AskWho(name) end
    dialog:Open(kind, name, guid)
end
Social.ShowPrompt = ShowPrompt

-- A Battle.net name's menu (a Battle.net whisper, the friends list) says which character the friend is on, as a
-- character's menu names the account. Titles only: the lists are kept by character.
function Social.ModifyBNetMenu(_, rootDescription, contextData)
    local id = contextData and Plain(contextData.bnetIDAccount)
    local account = type(id) == "number" and C_BattleNet and C_BattleNet.GetAccountInfoByID and C_BattleNet.GetAccountInfoByID(id)
    if not account then return end
    local lines = FriendLines("bnet", account)
    table.remove(lines, 1)
    if #lines == 0 then return end
    rootDescription:CreateDivider()
    for _, line in ipairs(lines) do rootDescription:CreateTitle(line[1]) end
end

function Social.ModifyMenu(_, rootDescription, contextData)
    local name, guid = MenuTarget(contextData or {})
    if not name then return end
    rootDescription:CreateDivider()
    -- Who a friend is, as their hover tooltip says: Daylight UI's chat box leaves name hovers to itself.
    local friend, account = Social.FriendOf(name, guid)
    if friend then
        for i, line in ipairs(FriendLines(friend, account, Plain(guid))) do
            local text = line[1]
            if i == 1 and line[2] then
                text = ("|cff%02x%02x%02x%s|r"):format(math.floor(line[2] * 255 + 0.5), math.floor(line[3] * 255 + 0.5), math.floor(line[4] * 255 + 0.5), text)
            end
            rootDescription:CreateTitle(text)
        end
    end
    for _, item in ipairs({
        { "good", L.GOOD_ADD, L.GOOD_EDIT, L.UNGOOD },
        { "note", L.NOTE_ADD, L.NOTE_EDIT, L.UNNOTE },
        { "black", L.BLACKLIST_ADD, L.BLACKLIST_EDIT, L.UNBLACKLIST },
    }) do
        local kind, addText, editText, removeText = item[1], item[2], item[3], item[4]
        local key, entry = Social.Lookup(kind, name, guid)
        if entry then
            rootDescription:CreateButton(editText, function() ShowPrompt(kind, key, entry.guid) end)
            rootDescription:CreateButton(removeText, function() Social.Remove(kind, key) end)
        else
            rootDescription:CreateButton(addText, function() ShowPrompt(kind, name, guid) end)
        end
    end
    -- Addon whispers reach neither the other faction nor someone offline.
    local which = contextData and contextData.which
    local member = contextData and contextData.clubMemberInfo
    local offline = which == "FRIEND_OFFLINE" or (type(member) == "table" and Enum and Enum.ClubMemberPresence
        and member.presence == Enum.ClubMemberPresence.Offline)
    if which ~= "ENEMY_PLAYER" and not offline then
        rootDescription:CreateButton(L.SHARE_WITH, function() ns.Share.Open({ recipient = name }) end)
    end
end

-- Wiring ------------------------------------------------------------------------------------------

local hookedFrames = {}

local function HookChatFrame(chatFrame)
    if chatFrame and not hookedFrames[chatFrame] and chatFrame.HookScript then
        hookedFrames[chatFrame] = true
        chatFrame:HookScript("OnHyperlinkEnter", Social.ShowLinkTooltip)
        chatFrame:HookScript("OnHyperlinkLeave", Social.HideLinkTooltip)
    end
end

-- Every chat window, whisper windows opened later included.
local function HookChatFrames()
    if ChatFrameUtil and ChatFrameUtil.ForEachChatFrame then
        ChatFrameUtil.ForEachChatFrame(HookChatFrame)
    else
        HookChatFrame(DEFAULT_CHAT_FRAME)
    end
end

if FCF_OpenTemporaryWindow then hooksecurefunc("FCF_OpenTemporaryWindow", HookChatFrames) end

if ChatFrameUtil and ChatFrameUtil.AddSenderNameFilter then
    ChatFrameUtil.AddSenderNameFilter(SenderNameFilter)
end
if Menu and Menu.ModifyMenu then
    for _, tag in ipairs(MENU_TAGS) do Menu.ModifyMenu(tag, Social.ModifyMenu) end
    for _, tag in ipairs({ "MENU_UNIT_BN_FRIEND", "MENU_UNIT_BN_FRIEND_OFFLINE" }) do Menu.ModifyMenu(tag, Social.ModifyBNetMenu) end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("GROUP_ROSTER_UPDATE")
frame:RegisterEvent("PARTY_INVITE_REQUEST")
frame:RegisterEvent("WHO_LIST_UPDATE")
frame:RegisterEvent("BN_FRIEND_INFO_CHANGED")
frame:RegisterEvent("BN_FRIEND_LIST_SIZE_CHANGED")
frame:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_LOGIN" then
        HookChatFrames()
        Social.CheckGroup()
    elseif event == "GROUP_ROSTER_UPDATE" then
        Social.CheckGroup()
    elseif event == "BN_FRIEND_INFO_CHANGED" or event == "BN_FRIEND_LIST_SIZE_CHANGED" then
        Social.FriendsChanged()
    elseif event == "WHO_LIST_UPDATE" then
        TakeWho()
    elseif event == "PARTY_INVITE_REQUEST" then
        -- The inviter's GUID is the 8th argument on Forever, the 7th elsewhere.
        local name, inviterGUID = ..., nil
        for i = 7, 8 do
            local arg = Plain((select(i, ...)))
            if IsPlayerGUID(arg) then inviterGUID = arg end
        end
        local key, entry = Social.Lookup("black", name, inviterGUID)
        if entry then
            -- On Forever the invite may carry the first name alone; the full name last seen for the GUID helps then.
            local current, known = Plain(name), Store.NameForGUID(Plain(inviterGUID))
            if not Store.RealmNames() and known and current and known:sub(1, #current) == current then current = known end
            Warn(L.BLACK_INVITE, key, current, entry)
        end
    end
end)
