local addonName, ns = ...

local Store = {}
ns.Store = Store

-- Row layout (arrays keep ChatArchiveDB small; it is parsed in full at login):
-- 1 time, 2 event subtype ("GUILD", "WHISPER_INFORM", "GAP", ...), 3 speaker or
-- whisper partner (string id), 4 text (count for GAP), 5 channel (string id; for a Battle.net whisper the
-- character the friend was on), 6 recording character (string id), 7 class file (string id), 8 for GAP the
-- count of each category ({ RAID = 12 }), else unused (false), 9 the speaker's GUID (string id), 10 the
-- shared scope the line was heard in (string id). Rows recorded before a field was kept lack 9, 10 and a
-- gap's counts, and hold 0 for a whisper's character. Ids index db.strings; 0 is none.
-- Rows stay in time order: Prune depends on it.
--
-- Shared scopes: guild, officer, channel and Battle.net chat is heard by every character of the account
-- that is in the same guild or channel, so such a row is stored once, with its scope, and each character
-- whose memberships (db.members) include that scope sees it:
--   "g:<guild club id>"                               guild and officer chat
--   "c:<server>:<channel>"                            custom channels
--   "z:<server>:<faction>:<channel with its zone>"    zone channels (General, Trade, LocalDefense)
--   "bn"                                              Battle.net whispers, which reach the account
-- A server is what Store.Server() returns. Forever archives from before it hold "c::" and "z::" scopes.

Store.CATEGORIES = { "GUILD", "OFFICER", "PARTY", "RAID", "INSTANCE", "WHISPER", "BN_WHISPER", "SAY", "YELL", "EMOTE", "CHANNEL" }

local CATEGORY_OF = {
    SAY = "SAY", YELL = "YELL", EMOTE = "EMOTE",
    GUILD = "GUILD", OFFICER = "OFFICER",
    PARTY = "PARTY", PARTY_LEADER = "PARTY",
    RAID = "RAID", RAID_LEADER = "RAID", RAID_WARNING = "RAID",
    INSTANCE_CHAT = "INSTANCE", INSTANCE_CHAT_LEADER = "INSTANCE",
    WHISPER = "WHISPER", WHISPER_INFORM = "WHISPER",
    BN_WHISPER = "BN_WHISPER", BN_WHISPER_INFORM = "BN_WHISPER",
    CHANNEL = "CHANNEL", COMMUNITIES_CHANNEL = "CHANNEL",
    GAP = "GAP",
}
Store.CATEGORY_OF = CATEGORY_OF

local DEFAULT_RECORD = {
    GUILD = true, OFFICER = true, PARTY = true, RAID = true, INSTANCE = true,
    WHISPER = true, BN_WHISPER = true, SAY = true, YELL = true, EMOTE = false, CHANNEL = true,
}

local DEFAULT_MAX_ROWS = 100000
local PRUNE_SLACK = 2000

local db, rows, strings, idOf
local playerName
local searchCache = {}
local realmNames
local speakerCache = {}   -- sender id -> recorder id -> full name, realm clients only; ids change in Compact


local function IsSecret(v)
    return issecretvalue ~= nil and issecretvalue(v) == true
end

function Store.Intern(s)
    if s == nil or s == "" then return 0 end
    local id = idOf[s]
    if not id then
        id = #strings + 1
        strings[id] = s
        idOf[s] = id
    end
    return id
end

function Store.String(id)
    if not id or id == 0 then return nil end
    return strings[id]
end

function Store.Rows() return rows end
function Store.Count() return #rows end
function Store.Settings() return db.settings end

-- The characters Battle.net friends were seen playing: GUID -> BattleTag. The game knows a friend's
-- character only while they are on it.
function Store.BNetCharacters() return db.bnetCharacters end
function Store.PlayerName() return playerName end

local characters = {}
local ownGUIDs = {}   -- the account's characters' GUIDs (db.guids)

-- Characters on this account that have recorded chat, sorted; the logged-in one always included.
function Store.Characters()
    local list = {}
    for name in pairs(characters) do list[#list + 1] = name end
    table.sort(list)
    return list
end

-- A unit's name keyed like chat senders: Forever names are region-unique ("First Surname", no realm)
-- and UnitName may return the surname apart; elsewhere the second part is the realm.
function Store.JoinName(name, second)
    -- A secret's type() is "string" and comparing it errors, so the secret test comes first.
    if IsSecret(name) or IsSecret(second) or type(name) ~= "string" or name == "" then return nil end
    if type(second) ~= "string" or second == "" then return name end
    if RegionalUniqueNamesEnabled and RegionalUniqueNamesEnabled() then
        local consts = Constants and Constants.CharacterNameSeparatorConsts
        return name .. (consts and consts.CHARACTERNAME_SURNAME_SEPARATOR or " ") .. second
    end
    return name .. "-" .. second
end

-- Realm clients name players "Name-Realm"; Forever's region-unique names carry no realm.
function Store.RealmNames()
    return not (RegionalUniqueNamesEnabled and RegionalUniqueNamesEnabled())
end

-- The spelling names are keyed and compared by. On realm clients: "Name-Realm" with the realm as chat
-- writes it (no spaces or hyphens), `realm` (the player's own when not given) for a name without one; on
-- Forever, the name.
function Store.FullName(name, realm)
    if IsSecret(name) or type(name) ~= "string" or name == "" or not Store.RealmNames() then return name end
    local base, own = name:match("^([^%-]+)%-(.+)$")
    if base then return base .. "-" .. (own:gsub("[%s%-]", "")) end
    realm = realm or (GetNormalizedRealmName and GetNormalizedRealmName())
    if type(realm) ~= "string" or realm == "" then return name end
    return name .. "-" .. realm
end

-- The server the logged-in character plays on, nil while the client does not tell: the realm on realm
-- clients; on Forever, whose realm name is empty, the realm id in the character's GUID.
function Store.Server()
    if Store.RealmNames() then
        local realm = GetNormalizedRealmName and GetNormalizedRealmName()
        return type(realm) == "string" and realm ~= "" and realm or nil
    end
    local ok, guid = pcall(UnitGUID, "player")
    if not ok or IsSecret(guid) or type(guid) ~= "string" then return nil end
    return guid:match("^Player%-(%d+)%-")
end

-- The server a character of the account plays on; on Forever, nil until it has logged in with this version.
function Store.ServerOf(name)
    if type(name) ~= "string" then return nil end
    return db.servers[name] or (Store.RealmNames() and name:match("%-(.+)$")) or nil
end

-- A unit's GUID and name, nil where the client keeps them secret or refuses the unit (restricted
-- PvP tokens).
function Store.UnitIdentity(unit)
    local okGUID, guid = pcall(UnitGUID, unit)
    local okName, name, second = pcall(UnitName, unit)
    guid = okGUID and not IsSecret(guid) and type(guid) == "string" and guid or nil
    return guid, okName and Store.FullName(Store.JoinName(name, second)) or nil
end

-- The logged-in character; off Forever the realm tells same-named characters apart.
local function CharacterName()
    local name, second = UnitName("player")
    if not Store.RealmNames() then return Store.JoinName(name, second) end
    if IsSecret(name) or type(name) ~= "string" or name == "" then return nil end
    name = Store.FullName(name)
    -- Until the client knows the realm, the name alone is not yet this character's.
    if not name:find("-", 1, true) then return nil end
    return name
end

local function Init()
    ChatArchiveDB = ChatArchiveDB or {}
    db = ChatArchiveDB
    db.version = db.version or 1
    db.strings = db.strings or {}
    db.rows = db.rows or {}
    db.settings = db.settings or {}
    local s = db.settings
    s.record = s.record or {}
    for cat, on in pairs(DEFAULT_RECORD) do
        if s.record[cat] == nil then s.record[cat] = on end
    end
    s.skipChannels = s.skipChannels or {}
    s.maxRows = s.maxRows or DEFAULT_MAX_ROWS
    s.maxDays = s.maxDays or 0
    s.knownChannels = s.knownChannels or {}
    db.backfill = nil
    db.nameByGUID = db.nameByGUID or {}
    db.bnetCharacters = db.bnetCharacters or {}
    db.members = db.members or {}
    db.servers = db.servers or {}
    db.guids = db.guids or {}
    ownGUIDs = {}
    for _, guid in pairs(db.guids) do ownGUIDs[guid] = true end
    db.lists = db.lists or {}
    db.lists.black = db.lists.black or db.blacklist or {}
    db.lists.good = db.lists.good or {}
    db.lists.note = db.lists.note or {}
    db.blacklist = nil
    -- Entries before notes: one reason.
    for _, entry in pairs(db.lists.black) do
        if not entry.notes then
            entry.notes = entry.reason and { { text = entry.reason, at = entry.at, by = entry.by } } or {}
            entry.reason = nil
        end
    end
    s.showLevel = nil

    strings, rows = db.strings, db.rows
    idOf = {}
    for i, str in ipairs(strings) do idOf[str] = i end
    searchCache = {}
    realmNames, speakerCache = Store.RealmNames(), {}

    -- Battle.net whispers always belonged to the account.
    local bn = Store.Intern("bn")
    for _, row in ipairs(rows) do
        if (row[2] == "BN_WHISPER" or row[2] == "BN_WHISPER_INFORM") and not row[10] then
            row[8], row[9], row[10] = row[8] or false, row[9] or 0, bn
        end
    end

end

local STRING_FIELDS = { 3, 5, 6, 7, 9, 10 }

-- After the login prune: drops the strings no row refers to any more, renumbering the rest, so the
-- table stays as bounded as the archive.
local function Compact()
    local map, kept = {}, {}
    for _, row in ipairs(rows) do
        for _, field in ipairs(STRING_FIELDS) do
            local id = row[field]
            if type(id) == "number" and id ~= 0 and not map[id] then
                kept[#kept + 1] = strings[id]
                map[id] = #kept
            end
        end
    end
    if #kept == #strings then return end
    for _, row in ipairs(rows) do
        for _, field in ipairs(STRING_FIELDS) do
            local id = row[field]
            if type(id) == "number" and id ~= 0 then row[field] = map[id] end
        end
    end
    db.strings, strings, idOf = kept, kept, {}
    for i, str in ipairs(kept) do idOf[str] = i end
    speakerCache = {}
end

-- After the login prune: which characters have rows, and the GUID map trimmed to the senders the
-- archive still holds, which keeps the map as bounded as the archive itself.
local function Survey()
    characters = {}
    local senders, full = {}, Store.RealmNames()
    for _, row in ipairs(rows) do
        local name = row[6] ~= 0 and strings[row[6]]
        if name then characters[name] = true end
        -- A line a character said itself carries its GUID, for alts that have not logged in since.
        if name and row[3] == row[6] and row[9] and row[9] ~= 0 then ownGUIDs[strings[row[9]]] = true end
        -- nameByGUID holds full names.
        if row[3] ~= 0 then senders[full and Store.SpeakerOf(row) or strings[row[3]]] = true end
    end
    for name in pairs(db.members) do characters[name] = true end
    for guid, name in pairs(db.nameByGUID) do
        if not senders[name] then db.nameByGUID[guid] = nil end
    end
end

local function NotifyReset()
    searchCache = {}
    if Store.onReset then Store.onReset() end
end

-- Rows per bucket since the last Trim: a server, "" for characters whose server is not known, and "bn"
-- for Battle.net whispers, which belong to the account rather than to the server they were heard on.
local serverRows = {}

-- A row's bucket.
local function Buckets()
    local keyOf, bn = {}, idOf["bn"]
    return function(row)
        if bn and row[10] == bn then return "bn" end
        local id = row[6]
        local key = keyOf[id]
        if not key then
            key = Store.ServerOf(strings[id]) or ""
            keyOf[id] = key
        end
        return key
    end
end

-- Rows recorded on the logged-in character's server, which the count limit applies to.
function Store.ServerCount() return serverRows[Store.ServerOf(playerName) or ""] or 0 end

-- Drops the oldest rows past the age limit and, server by server, past the count limit; true when it
-- dropped any. Each server keeps its own count, so a busy one never pushes another's history out.
local function Trim(now)
    local s = db.settings
    local first = 1
    if s.maxDays and s.maxDays > 0 then
        local cutoff = (now or time()) - s.maxDays * 86400
        while rows[first] and rows[first][1] < cutoff do first = first + 1 end
    end
    local bucket, counts, over = Buckets(), {}, {}
    for i = first, #rows do
        local k = bucket(rows[i])
        counts[k] = (counts[k] or 0) + 1
    end
    local dropping = first > 1
    for k, n in pairs(counts) do
        if n > s.maxRows then
            over[k], counts[k], dropping = n - s.maxRows, s.maxRows, true
        end
    end
    serverRows = counts
    if not dropping then return false end
    local kept = {}
    for i = first, #rows do
        local row = rows[i]
        local k = bucket(row)
        if (over[k] or 0) > 0 then over[k] = over[k] - 1 else kept[#kept + 1] = row end
    end
    db.rows = kept
    rows = kept
    return true
end

-- Interned strings are kept: they are small.
function Store.Prune(now)
    if Trim(now) then NotifyReset() end
end

local listeners = {}

-- fn(row, pruned): pruned means the append also trimmed the archive (and reset any open search).
function Store.OnAppend(fn) listeners[#listeners + 1] = fn end

local function Notify(row, pruned)
    for _, fn in ipairs(listeners) do fn(row, pruned) end
end

local function Append(row)
    rows[#rows + 1] = row
    local bn = idOf["bn"]
    local k = bn and row[10] == bn and "bn" or Store.ServerOf(playerName) or ""
    serverRows[k] = (serverRows[k] or 0) + 1
    local pruned = serverRows[k] > db.settings.maxRows + PRUNE_SLACK
    if pruned then Store.Prune() end
    Notify(row, pruned)
end

-- `who` is the sender as the chat event names it.
local function NewRow(t, subtype, who, text, channel, class, guid, scope)
    if IsSecret(guid) or type(guid) ~= "string" or guid:sub(1, 7) ~= "Player-" then guid = nil end
    return {
        t, subtype, Store.Intern(who), text, Store.Intern(channel),
        Store.Intern(playerName), Store.Intern(class), false, Store.Intern(guid), Store.Intern(scope),
    }
end

local function GuildScope()
    local club = C_Club and C_Club.GetGuildClubId and C_Club.GetGuildClubId()
    if club and not IsSecret(club) then return "g:" .. tostring(club) end
    return nil
end

-- nil while the server is not known: the line is then kept for its recorder alone.
local function ChannelScope(channel, zoneChannelID, channelName, channelBaseName)
    local server = Store.Server()
    if not server then return nil end
    if type(zoneChannelID) == "number" and zoneChannelID > 0 then
        local full = channelBaseName
        if type(full) ~= "string" or full == "" then full = tostring(channelName or ""):gsub("^%d+%.%s*", "") end
        local faction = UnitFactionGroup and UnitFactionGroup("player")
        return "z:" .. server .. ":" .. tostring(faction or "") .. ":" .. full
    end
    return "c:" .. server .. ":" .. channel
end

local migratedGuild

-- The logged-in character is in this scope; its guild rows from before scopes were kept are its guild's.
local function Join(scope)
    if not scope or not playerName then return end
    local mine = db.members[playerName]
    if not mine then mine = {}; db.members[playerName] = mine end
    mine[scope] = true
    if scope:sub(1, 2) == "g:" and migratedGuild ~= scope then
        migratedGuild = scope
        local me, id = idOf[playerName], Store.Intern(scope)
        for _, row in ipairs(rows) do
            if row[6] == me and (row[2] == "GUILD" or row[2] == "OFFICER") and not row[10] then
                row[8], row[9], row[10] = row[8] or false, row[9] or 0, id
            end
        end
    end
end

-- A channel scope from before scopes named the server ("c::", "z::"), on Forever.
local function Legacy(scope) return scope:find("^[cz]::") ~= nil end

-- Legacy scopes move to their recorder's server once it is known, and so do the memberships of the
-- characters on it; until then such a line is its recorder's alone.
local function MoveLegacyScopes()
    if not realmNames then
        -- Characters that have not logged in since: their server from lines they sent themselves.
        for _, row in ipairs(rows) do
            local by = row[6]
            if by ~= 0 and row[3] == by and row[9] and row[9] ~= 0 and not db.servers[strings[by]] then
                db.servers[strings[by]] = strings[row[9]]:match("^Player%-(%d+)%-")
            end
        end
    end
    local function Moved(scope, server) return scope:sub(1, 2) .. server .. scope:sub(3) end
    for _, row in ipairs(rows) do
        local scope = row[10] and row[10] ~= 0 and strings[row[10]]
        if scope and Legacy(scope) then
            local server = Store.ServerOf(strings[row[6]])
            if server then row[10] = Store.Intern(Moved(scope, server)) end
        end
    end
    for name, scopes in pairs(db.members) do
        local server = Store.ServerOf(name)
        if server then
            local old = {}
            for scope in pairs(scopes) do if Legacy(scope) then old[#old + 1] = scope end end
            for _, scope in ipairs(old) do
                scopes[scope] = nil
                scopes[Moved(scope, server)] = true
            end
        end
    end
end

-- String ids of the scopes a character shares in, for Query's filter.
function Store.ScopeIdsOf(name)
    local ids = {}
    for scope in pairs(db.members[name] or {}) do
        local id = idOf[scope]
        if id and not Legacy(scope) then ids[id] = true end
    end
    return ids
end

-- Account-wide lists ("black", "good", "note"): name (as chat names the player) -> { guid, at, by, notes }.
function Store.List(kind) return db.lists[kind] end

-- A row's speaker by full name: on realm clients chat leaves out the realm of a sender from the
-- recorder's own realm.
function Store.SpeakerOf(row)
    local id, by = row[3], row[6]
    local who = Store.String(id)
    if not who or not realmNames or CATEGORY_OF[row[2]] == "BN_WHISPER" then return who end
    local byRecorder = speakerCache[id]
    if not byRecorder then byRecorder = {}; speakerCache[id] = byRecorder end
    local full = byRecorder[by]
    if not full then
        full = Store.FullName(who, Store.ServerOf(Store.String(by)))
        byRecorder[by] = full
    end
    return full
end

-- Player names in the archive, possibly repeated (Battle.net rows keep BattleTags, not player names).
function Store.Senders()
    local seen, list = {}, {}
    for _, row in ipairs(rows) do
        local id, by = row[3], row[6]
        if id ~= 0 and row[2] ~= "GAP" and CATEGORY_OF[row[2]] ~= "BN_WHISPER" then
            -- On realm clients the same sender string recorded on another realm is another player there.
            local recorders = seen[id]
            if not recorders then recorders = {}; seen[id] = recorders end
            if not recorders[realmNames and by or 0] then
                recorders[realmNames and by or 0] = true
                list[#list + 1] = Store.SpeakerOf(row)
            end
        end
    end
    for _, name in pairs(db.nameByGUID) do list[#list + 1] = name end
    return list
end

-- The sender name live chat last used for this GUID.
function Store.NameForGUID(guid)
    if type(guid) ~= "string" or guid == "" then return nil end
    return db.nameByGUID[guid]
end

-- Consecutive restricted messages collapse into one GAP row, counted by category; only the never-secret
-- event name is used. A row continued is always this session's, so it has its counts.
local function AddGap(category)
    local now = time()
    local last = rows[#rows]
    local me = Store.Intern(playerName)
    if last and last[2] == "GAP" and last[6] == me and Store.sessionHasGap then
        last[4] = last[4] + 1
        last[8][category] = (last[8][category] or 0) + 1
        last[1] = now
        Notify(last, false)
        return
    end
    Store.sessionHasGap = true
    Append({ now, "GAP", 0, 1, 0, me, 0, { [category] = 1 } })
end

-- channelBaseName carries the zone ("General - Elwynn Forest") for zone channels; keep the stable part.
-- A community's chat is the channel "Community:<club>:<stream>", which the chat shows by the community's
-- name ("Name - Stream" for a stream other than its main one); until the client knows the community, as is.
local function CommunityName(raw)
    if not raw:find("^Community:%d+:%d+$") or not (ChatFrameUtil and ChatFrameUtil.ResolveChannelName) then return raw end
    local ok, name = pcall(ChatFrameUtil.ResolveChannelName, raw)
    if ok and not IsSecret(name) and type(name) == "string" and name ~= "" then return name end
    return raw
end

local function ChannelKey(channelName, zoneChannelID, channelBaseName)
    local name = channelBaseName
    if type(name) ~= "string" or name == "" then
        name = type(channelName) == "string" and channelName:gsub("^%d+%.%s*", "") or nil
    end
    if not name or name == "" then return nil end
    name = CommunityName(name)
    if type(zoneChannelID) == "number" and zoneChannelID > 0 then
        name = name:gsub("%s+%-%s+.*$", "")
    end
    return name
end

-- The WoW character a Battle.net account is on, nil while it is not in WoW.
function Store.PlayingCharacter(account)
    local game = account and account.gameAccountInfo
    if not game or game.clientProgram ~= "WoW" or game.isOnline == false then return nil end
    local name = game.characterName
    if IsSecret(name) or type(name) ~= "string" or name == "" then return nil end
    return name
end

-- The BattleTag of a whisper's friend (the sender, or the one whispered to) and the character they are on.
local function BNetFriendOf(bnSenderID)
    if type(bnSenderID) ~= "number" or not C_BattleNet or not C_BattleNet.GetAccountInfoByID then return nil end
    local info = C_BattleNet.GetAccountInfoByID(bnSenderID)
    if not info then return nil end
    return info.battleTag, Store.PlayingCharacter(info)
end

local function ClassOf(guid)
    if type(guid) ~= "string" or guid == "" or not GetPlayerInfoByGUID then return nil end
    local ok, _, classFile = pcall(GetPlayerInfoByGUID, guid)
    if ok then return classFile end
    return nil
end

function Store.OnChatEvent(event, text, sender, _, channelName, _, _, zoneChannelID, _, channelBaseName, _, _, guid, bnSenderID)
    local subtype = event:sub(10)
    local category = CATEGORY_OF[subtype]
    if not category or category == "GAP" or not db.settings.record[category] then return end

    if IsSecret(text) or IsSecret(sender) or IsSecret(guid) or IsSecret(bnSenderID)
        or IsSecret(channelName) or IsSecret(channelBaseName) or IsSecret(zoneChannelID) then
        AddGap(category)
        return
    end
    if type(text) ~= "string" then return end
    -- A Battle.net community speaks with accounts, whose protected names cannot be kept.
    if subtype == "COMMUNITIES_CHANNEL" and type(sender) == "string" and sender:find("^|K") then return end

    local channel
    if category == "CHANNEL" then
        channel = ChannelKey(channelName, zoneChannelID, channelBaseName)
        if not channel then return end
        db.settings.knownChannels[channel] = true
        if db.settings.skipChannels[channel] then return end
    end

    local who, class
    if category == "BN_WHISPER" then
        who, channel = BNetFriendOf(bnSenderID)
    else
        -- Kept exactly as the chat frame links it (GetPlayerLink(arg2, ...)).
        who = type(sender) == "string" and sender ~= "" and sender or nil
        class = ClassOf(guid)
        if who and type(guid) == "string" and guid:sub(1, 7) == "Player-" then
            db.nameByGUID[guid] = Store.FullName(who)
        end
    end

    local scope
    if category == "GUILD" or category == "OFFICER" then
        scope = GuildScope()
    elseif category == "CHANNEL" then
        scope = ChannelScope(channel, zoneChannelID, channelName, channelBaseName)
    elseif category == "BN_WHISPER" then
        scope = "bn"
    end
    Join(scope)

    Append(NewRow(time(), subtype, who, text, channel, class, category ~= "BN_WHISPER" and guid or nil, scope))
end

-- Lower-cased, markup-free text of a row for matching; cached for the session, never saved.
function Store.SearchText(i)
    local cached = searchCache[i]
    if cached then return cached end
    local text = rows[i][4]
    if type(text) ~= "string" then return "" end
    text = text:gsub("|H.-|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        :gsub("|cn.-:", ""):gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|K.-|k", ""):lower()
    searchCache[i] = text
    return text
end

-- Deletes this server's history: what any of the account's characters recorded on it. Other servers'
-- history, Battle.net whispers (the account's) and the lines of characters whose server is not known stay.
function Store.Clear()
    local server, me = Store.ServerOf(playerName), idOf[playerName]
    local bucket, kept = Buckets(), {}
    for _, row in ipairs(rows) do
        local k = bucket(row)
        if k == "bn" or (row[6] ~= me and not (server and k == server)) then kept[#kept + 1] = row end
    end
    db.rows = kept
    rows = kept
    Compact()
    Survey()
    if playerName then characters[playerName] = true end
    Trim()
    Store.sessionHasGap = false
    NotifyReset()
end

-- Forgets one of the account's characters, never the logged-in one: what it alone could see is deleted, and a
-- shared line (guild, channel, Battle.net) another of the account's characters is in stays, as heard by it.
function Store.ForgetCharacter(name)
    if type(name) ~= "string" or name == playerName or not characters[name] then return false end
    local id, server = idOf[name], Store.ServerOf(name)
    -- Heirs by name, for a choice that does not change between runs; one on the same server first, which keeps
    -- the line in its server's count and history.
    local others, sameServer, anyone = {}, {}, {}
    for other in pairs(db.members) do
        if other ~= name then others[#others + 1] = other end
    end
    table.sort(others)
    for _, other in ipairs(others) do
        local same = server ~= nil and Store.ServerOf(other) == server
        for scope in pairs(db.members[other]) do
            if same then sameServer[scope] = sameServer[scope] or other end
            anyone[scope] = anyone[scope] or other
        end
    end
    local kept = {}
    for _, row in ipairs(rows) do
        if not id or row[6] ~= id then
            kept[#kept + 1] = row
        else
            local scope = row[10] and row[10] ~= 0 and strings[row[10]]
            local heir = scope and not Legacy(scope) and (sameServer[scope] or anyone[scope])
            if heir then
                -- A sender written without a realm is of the recorder's: the heir's could be another.
                if realmNames and row[3] ~= 0 then row[3] = Store.Intern(Store.SpeakerOf(row)) end
                row[6] = Store.Intern(heir)
                kept[#kept + 1] = row
            end
        end
    end
    db.rows, rows = kept, kept
    db.members[name], db.servers[name], db.guids[name] = nil, nil, nil
    ownGUIDs = {}
    for _, guid in pairs(db.guids) do ownGUIDs[guid] = true end
    Compact()
    Survey()
    if playerName then characters[playerName] = true end
    Trim()
    NotifyReset()
    return true
end

local CHAT_EVENTS = {
    "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_EMOTE",
    "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER",
    "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER",
    "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING",
    "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER",
    "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM",
    "CHAT_MSG_BN_WHISPER", "CHAT_MSG_BN_WHISPER_INFORM",
    "CHAT_MSG_CHANNEL", "CHAT_MSG_COMMUNITIES_CHANNEL",
}

-- One of the account's characters. A GUID decides, as for the lists: whoever takes a character's old name
-- after a rename is someone else. Without one, the name: the logged-in character's, or one that recorded.
function Store.IsOwnCharacter(name, guid)
    if type(guid) == "string" and not IsSecret(guid) and guid:sub(1, 7) == "Player-" then return ownGUIDs[guid] == true end
    if IsSecret(name) or type(name) ~= "string" then return false end
    return characters[Store.FullName(name)] == true
end

-- Each character's GUID, noted at login: an alt's cannot be asked for while it is offline.
local function NoteGUID()
    local ok, guid = pcall(UnitGUID, "player")
    if not playerName or not ok or IsSecret(guid) or type(guid) ~= "string" or guid:sub(1, 7) ~= "Player-" then return end
    db.guids[playerName] = guid
    ownGUIDs[guid] = true
end

-- True when it learnt the logged-in character's server.
local function NoteServer()
    local server = Store.Server()
    if not playerName or not server or db.servers[playerName] == server then return false end
    db.servers[playerName] = server
    return true
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_GUILD_UPDATE")
frame:SetScript("OnEvent", function(self, event, ...)
    if event == "PLAYER_LOGIN" then
        -- The realm half of the name is only guaranteed once the player is in the world.
        playerName = CharacterName()
        NoteGUID()
        if NoteServer() then
            MoveLegacyScopes()
            Store.Prune()
        end
        if playerName then characters[playerName] = true end
        Join("bn")
        Join(GuildScope())
    elseif event == "PLAYER_GUILD_UPDATE" then
        Join(GuildScope())
    elseif event == "ADDON_LOADED" then
        if ... ~= addonName then return end
        self:UnregisterEvent("ADDON_LOADED")
        Init()
        playerName = CharacterName()
        NoteGUID()
        NoteServer()
        MoveLegacyScopes()
        Store.Prune()
        Compact()
        Survey()
        if playerName then characters[playerName] = true end
        for _, e in ipairs(CHAT_EVENTS) do self:RegisterEvent(e) end
        if Store.onReady then Store.onReady() end
    else
        Store.OnChatEvent(event, ...)
    end
end)
