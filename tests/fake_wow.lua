-- A minimal WoW client for loading ChatArchive under luajit: frames, events, timers,
-- secret values and the Blizzard link helpers the addon calls.
local W = {}

-- The fake's own code keeps Lua's type(); the addon gets the client's, which calls a secret a string.
local type = type

local ADDON_DIR = (arg and arg[0] or ""):match("^(.*)/tests/") or "."
-- CHATARCHIVE_DIR runs the suite against another copy of the addon, such as an unzipped release.
ADDON_DIR = os.getenv("CHATARCHIVE_DIR") or (ADDON_DIR .. "/ChatArchive")

-- The addon's files in TOC order.
local function TocFiles()
    local files = {}
    for line in io.lines(ADDON_DIR .. "/ChatArchive.toc") do
        if line:match("%.lua%s*$") and not line:match("^#") then files[#files + 1] = line:match("^%s*(.-)%s*$") end
    end
    return files
end

-- A secret behaves like the client's: any use other than passing it along errors.
local function Forbidden() error("secret value used", 2) end
local SECRET_MT = {
    __index = Forbidden, __newindex = Forbidden, __concat = Forbidden, __len = Forbidden,
    __lt = Forbidden, __le = Forbidden, __call = Forbidden, __eq = Forbidden,
}
function W.Secret() return setmetatable({}, SECRET_MT) end
local function IsSecret(v) return type(v) == "table" and getmetatable(v) == SECRET_MT end

local frames, timers

local function NewObject(kind, name)
    local o = {
        kind = kind, scripts = {}, hooks = {}, events = {}, shown = true,
        text = "", checked = false, messages = {}, children = {},
        points = {}, width = 0, height = 0, parent = false, lines = {}, history = {}, hyperlink = false,
        title = "", maxLetters = 0,
    }
    local methods = {}
    function methods:SetScript(s, f) self.scripts[s] = f end
    function methods:GetScript(s) return self.scripts[s] end
    function methods:HookScript(s, f) self.hooks[s] = self.hooks[s] or {}; table.insert(self.hooks[s], f) end
    function methods:RegisterEvent(e) self.events[e] = true end
    function methods:UnregisterEvent(e) self.events[e] = nil end
    function methods:Show() local was = self.shown; self.shown = true; if not was then W.Run(self, "OnShow") end end
    function methods:Hide() self.shown = false end
    function methods:IsShown() return self.shown end
    function methods:SetShown(v) if v then self:Show() else self:Hide() end end
    function methods:SetText(t)
        self.text = t or ""
        table.insert(self.history, self.text)
    end
    function methods:GetText() return self.text end
    function methods:SetFocus() self.focused = true end
    function methods:HighlightText() self.highlighted = true end
    function methods:GetTextWidth() return 7 * #(self.text or "") end
    methods.GetStringWidth = methods.GetTextWidth
    function methods:SetJustifyH(j) self.justifyH = j end
    function methods:GetJustifyH() return self.justifyH or "CENTER" end
    function methods:IsVisible() return self.shown end
    function methods:SetEnabled(v) self.disabled = not v end
    function methods:IsEnabled() return not rawget(self, "disabled") end
    function methods:HasFocus() return false end
    function methods:SetChecked(v) self.checked = v and true or false end
    function methods:GetChecked() return self.checked end
    function methods:AddMessage(m, r, g, b) table.insert(self.messages, { text = m, r = r, g = g, b = b }) end
    function methods:Clear() self.messages = {}; self.scrollOffset = 0 end
    -- A message list's scroll position, as the client's: whole messages up from the newest at the bottom.
    function methods:GetNumMessages() return #self.messages end
    function methods:GetNumVisibleLines() return rawget(self, "visibleCount") or 10 end
    function methods:GetMaxScrollRange() return math.max(#self.messages - (self:GetNumVisibleLines() - 1), 0) end
    function methods:GetScrollOffset() return rawget(self, "scrollOffset") or 0 end
    function methods:SetScrollOffset(o) self.scrollOffset = math.max(0, math.min(self:GetMaxScrollRange(), o)) end
    function methods:ScrollUp() self:SetScrollOffset(self:GetScrollOffset() + 1) end
    function methods:ScrollDown() self:SetScrollOffset(self:GetScrollOffset() - 1) end
    function methods:PageUp() self:SetScrollOffset(self:GetScrollOffset() + self:GetNumVisibleLines()) end
    function methods:PageDown() self:SetScrollOffset(self:GetScrollOffset() - self:GetNumVisibleLines()) end
    function methods:ScrollToTop() self:SetScrollOffset(self:GetMaxScrollRange()) end
    function methods:ScrollToBottom() self.scrollOffset = 0 end
    function methods:CreateFontString() return NewObject("FontString") end
    function methods:SetupMenu(generator) self.menuGenerator = generator end
    function methods:SetTitle(t) self.title = t end
    function methods:SetMaxLetters(n) self.maxLetters = n end
    function methods:GetMaxLetters() return self.maxLetters end
    function methods:Insert(s) self.text = (self.text or "") .. s end
    function methods:AddLine(text) table.insert(self.lines, text) end
    function methods:ClearLines() self.lines = {} end
    function methods:SetPoint(point, rel, relPoint, x, y)
        table.insert(self.points, { point = point, rel = rel, relPoint = relPoint, x = x, y = y })
    end
    function methods:ClearAllPoints() self.points = {} end
    function methods:SetAlpha(a) self.alpha = a end
    function methods:GetAlpha() return self.alpha or 1 end
    function methods:IsMouseOver() return self.mouseOver == true end
    function methods:SetSize(w, h) self.width, self.height = w, h end
    function methods:SetWidth(w) self.width = w end
    function methods:GetWidth() return self.width end
    function methods:GetParent() return self.parent end
    -- A plate carrying a unit addons may not touch makes a frame put on it forbidden, for good.
    function methods:SetParent(parent)
        self.parent = parent
        if type(parent) == "table" and rawget(parent, "poisons") then self.forbidden = true end
    end
    function methods:IsForbidden() return rawget(self, "forbidden") == true end
    function methods:GetChildren() return unpack(self.children) end
    function methods:GetFont() return self.fontFile or "Fonts\\ARHei.ttf", self.fontSize or 14, self.fontFlags or "" end
    function methods:SetFont(file, size, flags) self.fontFile, self.fontSize, self.fontFlags = file, size, flags end
    function methods:GetShadowOffset() return rawget(self, "shadowX") or 0, rawget(self, "shadowY") or 0 end
    function methods:SetShadowOffset(x, y) self.shadowX, self.shadowY = x, y end
    function methods:GetShadowColor() return unpack(rawget(self, "shadowColor") or { 0, 0, 0, 1 }) end
    function methods:SetShadowColor(r, g, b, a) self.shadowColor = { r, g, b, a } end
    function methods:GetSpacing() return rawget(self, "spacing") or 0 end
    function methods:SetSpacing(n) self.spacing = n end
    function methods:CreateTexture()
        local texture = NewObject("Texture")
        texture.parent = self
        return texture
    end
    function methods:SetTexture(file) self.file = file end
    function methods:CreateAnimationGroup() return NewObject("AnimationGroup") end
    function methods:CreateAnimation() return NewObject("Animation") end
    function methods:ItemRefSetHyperlink(link)
        self.hyperlink = link
        self.shown = true
    end
    methods.SetHyperlink = methods.ItemRefSetHyperlink
    if kind == "CheckButton" then o.Text = NewObject("FontString") end
    -- Any other method is a no-op, except those the client being modelled lacks.
    setmetatable(o, { __index = function(self, k)
        if W.absent[k] then return nil end
        if rawget(self, "forbidden") and k ~= "IsForbidden" then
            return function() error("Attempt to access forbidden object from code tainted by an AddOn") end
        end
        return methods[k] or function() end
    end })
    if name then _G[name] = o end
    table.insert(frames, o)
    return o
end

function W.Run(obj, script, ...)
    if obj.scripts[script] then obj.scripts[script](obj, ...) end
    for _, f in ipairs(obj.hooks[script] or {}) do f(obj, ...) end
end

function W.Fire(event, ...)
    for _, f in ipairs(frames) do
        if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
    end
end

-- Runs the timers due within a minute, and those they start, until none is left; longer ones (waits
-- for another player) only run when W.FlushTimers(true) says that time has passed.
function W.FlushTimers(includeLong)
    local ran = true
    while ran do
        ran = false
        local batch = timers
        timers = {}
        for _, t in ipairs(batch) do
            if t.delay < 60 or includeLong then
                ran = true
                if not t.cancelled then t.fn() end
            else
                table.insert(timers, t)
            end
        end
    end
end

-- Mimics LinkUtil.FormatLink.
local function FormatLink(linkType, text, ...)
    local parts = { linkType }
    for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
    return "|H" .. table.concat(parts, ":") .. "|h" .. text .. "|h"
end

-- SavedVariables as the client writes them: plain data only, secrets become nil.
local function Persist(v)
    if IsSecret(v) then return nil end
    if type(v) ~= "table" then
        assert(type(v) ~= "function", "function in saved variables")
        return v
    end
    local out = {}
    for k, val in pairs(v) do out[Persist(k)] = Persist(val) end
    return out
end

W.now = os.time({ year = 2026, month = 11, day = 20, hour = 21, min = 0, sec = 0 })
W.friends = {}
W.sendResults = {}
-- Addon whispers in flight between the fake's players; they survive switching who is logged in.
W.addonOut = {}

-- The client modelled: "forever" (the default), "retail" or "classic" (every classic client), from what
-- tools/check_api.py found differs between them in Blizzard's interface source.
function W.RealmClient() return W.client == "retail" or W.client == "classic" end

-- The logged-in player's name as other players' clients see it (addon message senders, whisper targets).
function W.CurrentName()
    if W.RealmClient() then
        local name = W.player or "林风"
        return name:find("-", 1, true) and name or name .. "-" .. (W.realm or "影之哀伤")
    end
    return W.player or (W.regional == false and "林风-影之哀伤" or "林风 远行")
end

-- PARTY_INVITE_REQUEST as the modelled client sends it: Forever has isCrossShard before the GUID.
function W.Invite(name, guid)
    if W.client == "classic" then
        W.Fire("PARTY_INVITE_REQUEST", name, false, false, false, true, false, guid)
    elseif W.client == "retail" then
        W.Fire("PARTY_INVITE_REQUEST", name, false, false, false, true, false, guid, false)
    else
        W.Fire("PARTY_INVITE_REQUEST", name, false, false, false, true, false, false, guid, false)
    end
end

-- Plain tables as a Lua literal (the fake codec's "CBOR").
function W.Serialize(value)
    local t = type(value)
    if t == "string" then return ("%q"):format(value) end
    if t == "number" or t == "boolean" then return tostring(value) end
    if t ~= "table" then return "nil" end
    local parts = {}
    for k, v in pairs(value) do parts[#parts + 1] = "[" .. W.Serialize(k) .. "]=" .. W.Serialize(v) end
    return "{" .. table.concat(parts, ",") .. "}"
end

-- Hands the addon whispers addressed to the player logged in now to their client, from who sent them.
function W.Deliver()
    local me, mine, rest = W.CurrentName(), {}, {}
    for _, m in ipairs(W.addonOut) do table.insert(m.target == me and mine or rest, m) end
    W.addonOut = rest
    for _, m in ipairs(mine) do
        W.Fire("CHAT_MSG_ADDON", m.prefix, m.message, m.chatType, m.from, m.target, 0, 0, "", 0)
    end
    W.FlushTimers()
    return mine
end
W.absent = {}
W.levels = {}
W.races = {}
W.party = {}
W.lineGUIDs = {}
W.friendList = {}
W.units = {}
W.who = {}
W.itemRefCalls = {}
W.prints = {}

local function InstallGlobals()
    frames, timers = {}, {}
    W.itemRefCalls = {}
    -- Only classic clients stack the chat bar in a layout, and only mainline ones have ItemRefSetHyperlink.
    W.absent = W.client == "classic" and { ItemRefSetHyperlink = true } or { GetLayoutChildren = true }
    _G.GetLocale = function() return W.locale or "zhCN" end
    -- The game's own words come in the client's language: W.locale "enUS", a Chinese one (the default), or
    -- "deDE" standing for every other.
    local lang = W.locale == "enUS" and "en" or (W.locale or "zhCN"):find("^zh") and "zh" or "de"
    local function By(en, zh, de) return lang == "en" and en or lang == "zh" and zh or de end
    _G.time = function(t) if t then return os.time(t) end return W.now end
    _G.date = os.date
    _G.issecretvalue = IsSecret
    _G.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
    _G.tinsert = table.insert
    _G.CopyTable = function(t) local c = {} for k, v in pairs(t) do c[k] = v end return c end
    _G.print = function(...) table.insert(W.prints, table.concat({ ... }, " ")) end
    _G.CreateFrame = function(kind, name, parent, template)
        local o = NewObject(kind, name)
        o.parent = parent
        if type(parent) == "table" and type(parent.children) == "table" then table.insert(parent.children, o) end
        if template == "ButtonFrameTemplate" then o.Inset = NewObject("Frame") end
        if template == "InputScrollFrameTemplate" then
            o.EditBox = NewObject("EditBox")
            o.EditBox.Instructions = NewObject("FontString")
            o.CharCount = NewObject("FontString")
        end
        return o
    end
    _G.UIParent = NewObject("Frame")
    _G.DEFAULT_CHAT_FRAME = NewObject("ScrollingMessageFrame")
    DEFAULT_CHAT_FRAME.width = 430
    _G.ChatFrame1ButtonFrame = NewObject("Frame")
    _G.ChatFrameMenuButton = NewObject("DropdownButton")
    -- W.chatBarHidden: another UI hides the chat frame's button bar. W.daylight: Daylight UI's chat, which
    -- hides it too, keeps the game's chat frames at alpha 0 and shows its own panel, which its plugin API
    -- (DaylightUI.API, major 1) hands out; its Attach serves only frames it reports made, never the panel.
    if W.chatBarHidden or W.daylight then ChatFrame1ButtonFrame.shown = false end
    _G.DaylightUI, W.skinned, W.daylightPlates = nil, nil, {}
    if W.daylight then
        local panel = NewObject("Frame", "DaylightUIChatPanel")
        panel.width = 640
        -- Its frames' shells by frame (W.shells): the chat panel's in the chat's own look, here with the
        -- accent a hover lit on its border.
        W.shells = { [panel] = { opts = { look = "Chat", bgAlpha = 0.6, panel = true, borderColor = { 1, 0.8, 0 } } } }
        local Style = {
            GetShell = function(f) return W.shells[f] end,
            Shell = function(f, opts)
                local shell = W.shells[f] or {}
                shell.opts = opts
                W.shells[f] = shell
                return shell
            end,
        }
        -- W.daylightBox: its own chat box's message list, in its own font ("Daylight" chat style).
        local box
        if W.daylightBox then
            box = NewObject("ScrollingMessageFrame", "DaylightUIChatBox")
            box:SetFont("Interface\\AddOns\\DaylightUI\\Media\\Fonts\\chat.ttf", 14, "")
            box:SetShadowOffset(1, -1)
            box:SetShadowColor(0, 0, 0, 0.9)
            box:SetSpacing(2)
        end
        -- It sets its own font on the game's chat frames. Its skin engine runs a plugin's skin as soon as
        -- it is registered (the game is past login), with its kit; W.skinned records what the kit dressed.
        DEFAULT_CHAT_FRAME:SetFont("Interface\\AddOns\\DaylightUI\\Media\\Fonts\\daylight.ttf", 15, "OUTLINE")
        -- Its Kit.Auto dresses the controls under a window as they are now (W.skinned.controls).
        W.skinned = { window = {}, auto = {}, controls = {} }
        local function walk(f)
            for _, c in ipairs(f.children) do
                W.skinned.controls[c] = true
                walk(c)
            end
        end
        local Kit = {
            Window = function(f)
                W.skinned.window[f] = true
                Style.Shell(f, { window = "Skins", quiet = true })
            end,
            Auto = function(f)
                W.skinned.auto[f] = true
                walk(f)
            end,
        }
        local view = { RegisterSkin = function(addon, fn)
            if addon ~= "ChatArchive" then return false end
            fn(Kit)
            return true
        end }
        -- Its own nameplates (W.daylightPlates), with a name part.
        _G.DaylightUI = { Style = Style, API = { major = 1, minor = W.daylightBox and 26 or 17,
            GetFrame = function(name) if name == "chat" then return panel end end,
            ChatLines = W.daylightBox and function(pane) if pane == "main" then return box end end or nil,
            Attach = function() return nil end,
            For = function() return view end,
            GetNameplate = function(unit) return W.daylightPlates[unit] end,
            GetPart = function(frame, part) return frame[part] end,
        } }
    end
    _G.ChatArchiveChatButton = nil
    _G.GameTooltip = NewObject("GameTooltip")
    _G.ChatFontNormal = {}
    _G.UISpecialFrames = {}
    _G.StaticPopupDialogs = {}
    _G.StaticPopup_Show = function(which, arg1, arg2, data)
        W.popup = which
        table.insert(W.popups, { which = which, arg1 = arg1, arg2 = arg2, data = data })
    end
    _G.SlashCmdList = {}
    _G.MenuResponse = { Open = 1, Refresh = 2, Close = 3, CloseAll = 4 }
    _G.YES, _G.NO = By("Yes", "是", "Ja"), By("No", "否", "Nein")
    _G.IsShiftKeyDown = function() return W.shift == true end
    -- Blizzard's tie between a message list and a MinimalScrollBar; records what it joined.
    _G.ScrollUtil = { InitScrollingMessageFrameWithScrollBar = function(list, bar, noMouseWheel)
        list.scrollBar, bar.list, bar.noMouseWheel = bar, list, noMouseWheel
    end }
    _G.C_Timer = {
        After = function(delay, fn) table.insert(timers, { fn = fn, delay = delay or 0 }) end,
        NewTimer = function(delay, fn)
            local t = { fn = fn, delay = delay or 0 }
            function t:Cancel() self.cancelled = true end
            table.insert(timers, t)
            return t
        end,
    }
    -- Forever by default: region-unique "First Surname" names, no realm in chat senders, and UnitName
    -- returning the player's name joined. W.regional = false models retail ("Name-Realm" senders).
    _G.RegionalUniqueNamesEnabled = not W.RealmClient() and function() return W.regional ~= false end or nil
    _G.Constants = { CharacterNameSeparatorConsts = { CHARACTERNAME_SURNAME_SEPARATOR = " " } }
    _G.GetTime = function() return W.now end
    _G.UnitFactionGroup = function() return W.faction or "Alliance" end
    _G.GetMaxLevelForPlayerExpansion = function() return 60 end
    _G.C_GuildInfo = { GuildRoster = function() end }
    local function Unit(unit) return W.party[unit] or W.units[unit] end
    _G.UnitExists = function(unit) return Unit(unit) ~= nil or unit == "player" end
    _G.UnitIsPlayer = function(unit)
        local u = Unit(unit)
        if u then return not u.npc end
        return unit == "player"
    end
    _G.UnitLevel = function(unit) local u = Unit(unit) return u and u.level or 0 end
    _G.UnitName = function(unit)
        local member = Unit(unit)
        if member then return member.name, member.surname end
        if W.unitNameSplit then return "林风", "远行" end
        -- Realm clients: the player's own realm is never returned.
        if W.RealmClient() then return (W.player or "林风"):match("^[^-]+") end
        return W.player or (W.regional == false and "林风" or "林风 远行")
    end
    _G.UnitGUID = function(unit)
        local member = Unit(unit)
        if member then return member.guid end
        -- The player's GUID carries their server's realm id (W.realmID); W.noPlayerGUID: not known at all,
        -- W.guidLate: not until the player is in the world.
        if unit == "player" and not W.noPlayerGUID and not (W.guidLate and not W.inWorld) then
            return "Player-" .. (W.realmID or 4372) .. "-0000000A"
        end
    end
    _G.IsInRaid = function() return false end
    _G.GetNumSubgroupMembers = function()
        local n = 0
        while W.party["party" .. (n + 1)] do n = n + 1 end
        return n
    end
    _G.GetNumGroupMembers = function() return 0 end
    _G.ACCEPT, _G.CANCEL = By("Accept", "接受", "Annehmen"), By("Cancel", "取消", "Abbrechen")
    _G.ChatFrame1 = NewObject("ScrollingMessageFrame")
    W.chatFrames = { ChatFrame1 }
    _G.hooksecurefunc = function(name, fn)
        local original = _G[name]
        _G[name] = function(...)
            local r = original(...)
            fn(...)
            return r
        end
    end
    -- Whisper windows: a new chat frame each.
    _G.FCF_OpenTemporaryWindow = function()
        local chatFrame = NewObject("ScrollingMessageFrame")
        table.insert(W.chatFrames, chatFrame)
        return chatFrame
    end
    W.senderFilters, W.menuMods, W.popups = {}, {}, {}
    W.communities = W.communities or {}
    _G.ChatFrameUtil = {
        AddSenderNameFilter = function(cb) table.insert(W.senderFilters, cb) end,
        ForEachChatFrame = function(fn) for _, f in ipairs(W.chatFrames) do fn(f) end end,
        -- A community's chat channel "Community:<club>:<stream>" as the chat shows it: the community's
        -- name (W.communities), or "" while the client has not loaded the community.
        ResolveChannelName = function(raw)
            local club = tonumber(raw:match("^Community:(%d+):%d+$") or "")
            if not club then return raw end
            return W.communities[club] or ""
        end,
    }
    _G.Menu = { ModifyMenu = function(tag, cb)
        W.menuMods[tag] = W.menuMods[tag] or {}
        table.insert(W.menuMods[tag], cb)
    end }
    _G.type = function(v) if IsSecret(v) then return "string" end return type(v) end
    _G.IsModifiedClick = function() return W.modified == true end
    _G.IsControlKeyDown = function() return W.ctrl == true end
    -- The addon reads Enum.ClubMemberPresence by name; the numbers here are the fake's own.
    _G.Enum = { ClubMemberPresence = { Unknown = 0, Online = 1, OnlineMobile = 2, Offline = 3, Away = 4, Busy = 5 },
        BattleNetFriendLevel = { BattleTag = 1, RealID = 2, Title = 3 },
        SendAddonMessageResult = { Success = 0, AddonMessageThrottle = 3, ChannelThrottle = 8,
        AddOnMessageLockdown = 11, TargetOffline = 12 } }
    -- A stand-in for CBOR, deflate and base64 with the same contract: round-trips plain tables, and
    -- decoding anything else fails.
    _G.C_EncodingUtil = {
        SerializeCBOR = function(value) return W.Serialize(value) end,
        DeserializeCBOR = function(text)
            local chunk = assert(loadstring("return " .. text))
            setfenv(chunk, {})
            return chunk()
        end,
        CompressString = function(s) return "Z" .. s end,
        DecompressString = function(s) assert(s:sub(1, 1) == "Z") return s:sub(2) end,
        EncodeBase64 = function(s) return (s:gsub(".", function(c) return ("%02x"):format(c:byte()) end)) end,
        DecodeBase64 = function(s)
            assert(#s % 2 == 0 and not s:find("[^%x]"))
            return (s:gsub("%x%x", function(h) return string.char(tonumber(h, 16)) end))
        end,
    }
    _G.MenuUtil = { CreateContextMenu = function(owner, generator) W.contextMenu = { owner = owner, generator = generator } end }
    W.dropdowns = {}
    -- Blizzard's player menu: records the context it would open the menu with.
    _G.UnitPopup_OpenMenu = function(which, contextData)
        table.insert(W.dropdowns, { which = which, name = contextData.name, chatFrame = contextData.chatFrame,
            ownerFrame = contextData.ownerFrame, guid = contextData.guid })
    end
    -- Nameplates (W.ShowPlate): a forbidden one is withheld from addons, as the client does in instances.
    W.plates, W.forbiddenPlates = {}, {}
    _G.C_NamePlate = {
        GetNamePlateForUnit = function(unit, includeForbidden)
            if W.forbiddenPlates[unit] and not includeForbidden then return nil end
            return W.plates[unit]
        end,
    }
    _G.ItemRefTooltip = NewObject("GameTooltip")
    ItemRefTooltip.shown = false
    _G.C_FriendList = {
        GetNumFriends = function() return #W.friendList end,
        GetFriendInfoByIndex = function(i) return W.friendList[i] end,
        IsFriend = function(guid)
            for _, f in ipairs(W.friendList) do if f.guid == guid then return true end end
            return false
        end,
        IsLegacyFriendSystemEnabled = function() return true end,
        GetNumWhoResults = function() return #W.who, #W.who end,
        GetWhoInfo = function(i) return W.who[i] end,
        -- Records the query; a test answers with W.who and WHO_LIST_UPDATE, as the server would.
        SendWho = function(filter) table.insert(W.whoQueries, filter) end,
    }
    -- Realm clients name the realm (W.realm, 影之哀伤 unless set); Forever's is empty, as a live archive
    -- shows. W.realmLate: the realm is unknown until the player is in the world.
    W.whoQueries = {}
    _G.WHO_TAG_EXACT = "n-"
    -- Forever's names keep their surname apart in a /who query.
    _G.C_NameUtil = not W.RealmClient() and { ReplaceSurnameSeparatorWithLinkSeparator = function(name) return (name:gsub(" ", "-")) end } or nil
    _G.GetNormalizedRealmName = function()
        if W.realmLate and not W.inWorld then return nil end
        if not W.RealmClient() and W.regional ~= false then return "" end
        return W.realm or "影之哀伤"
    end
    _G.Ambiguate = function(name) return (name:gsub("%-" .. (W.realm or "影之哀伤") .. "$", "")) end
    -- What the client knows of a player: the class from test GUIDs like "Player-WARRIOR-9", the race from
    -- W.races; real-looking GUIDs ("Player-4373-...") are players it knows nothing of.
    local classNames = By({ WARRIOR = "Warrior", MAGE = "Mage", ROGUE = "Rogue", HUNTER = "Hunter" },
        { WARRIOR = "战士", MAGE = "法师", ROGUE = "潜行者", HUNTER = "猎人" },
        { WARRIOR = "Krieger", MAGE = "Magier", ROGUE = "Schurke", HUNTER = "Jäger" })
    _G.GetPlayerInfoByGUID = function(guid)
        local class = guid:match("^Player%-(%u+)")
        local race = W.races[guid]
        return class and classNames[class], class, race, race and "Human", 2, nil, nil
    end
    _G.GetCreatureDifficultyColor = function() return { r = 1, g = 0.5, b = 0 } end
    _G.RAID_CLASS_COLORS = { MAGE = { colorStr = "ff3fc7eb" }, WARRIOR = { colorStr = "ffc69b6d" } }
    _G.ChatTypeInfo = setmetatable({}, { __index = function() return { r = 1, g = 0.5, b = 0.25 } end })
    -- Blizzard's own chat strings, in the client's language.
    _G.CHAT_GUILD_GET = By("|Hchannel:GUILD|h[Guild]|h %s: ", "|Hchannel:GUILD|h[公会]|h %s：", "|Hchannel:GUILD|h[Gilde]|h %s: ")
    _G.CHAT_OFFICER_GET = By("|Hchannel:OFFICER|h[Officer]|h %s: ", "|Hchannel:OFFICER|h[官员]|h %s：", "|Hchannel:OFFICER|h[Offizier]|h %s: ")
    _G.CHAT_PARTY_GET = By("|Hchannel:PARTY|h[Party]|h %s: ", "|Hchannel:PARTY|h[小队]|h %s：", "|Hchannel:PARTY|h[Gruppe]|h %s: ")
    _G.CHAT_PARTY_LEADER_GET = By("|Hchannel:PARTY|h[Party Leader]|h %s: ", "|Hchannel:PARTY|h[队长]|h %s：", "|Hchannel:PARTY|h[Gruppenanführer]|h %s: ")
    _G.CHAT_RAID_GET = By("|Hchannel:RAID|h[Raid]|h %s: ", "|Hchannel:RAID|h[团队]|h %s：", "|Hchannel:RAID|h[Schlachtzug]|h %s: ")
    _G.CHAT_RAID_WARNING_GET = By("[Raid Warning] %s: ", "[团队通知] %s：", "[Schlachtzugswarnung] %s: ")
    _G.CHAT_INSTANCE_CHAT_GET = By("|Hchannel:INSTANCE_CHAT|h[Instance]|h %s: ", "|Hchannel:INSTANCE_CHAT|h[副本]|h %s：", "|Hchannel:INSTANCE_CHAT|h[Instanz]|h %s: ")
    _G.CHAT_SAY_GET = By("%s says: ", "%s说：", "%s sagt: ")
    _G.CHAT_YELL_GET = By("%s yells: ", "%s大喊：", "%s schreit: ")
    _G.CHAT_WHISPER_GET = By("%s whispers: ", "%s悄悄地说：", "%s flüstert: ")
    _G.CHAT_WHISPER_INFORM_GET = By("To %s: ", "发送给%s：", "An %s: ")
    _G.CHAT_BN_WHISPER_GET = By("%s whispers: ", "%s悄悄地说：", "%s flüstert: ")
    _G.CHAT_BN_WHISPER_INFORM_GET = By("To %s: ", "发送给%s：", "An %s: ")
    _G.GetPlayerLink = function(name, text, lineID, chatType, chatTarget)
        if lineID or chatType or chatTarget then
            return FormatLink("player", text, name, lineID or 0, chatType or 0, chatTarget or "")
        end
        return FormatLink("player", text, name)
    end
    _G.GetBNPlayerLink = function(name, text, id, lineID, chatType, chatTarget)
        return FormatLink("BNplayer", text, name, id, lineID or 0, chatType, chatTarget)
    end
    _G.SetItemRef = function(link, text, button, chatFrame)
        table.insert(W.itemRefCalls, { link = link, text = text, button = button, frame = chatFrame })
    end
    -- W.friends: Battle.net friends { sessionID, battleTag, accountName, note, character = { name, guid,
    -- level, area } while they play a WoW character }.
    local function Account(f)
        local c = f.character
        return { bnetAccountID = f.sessionID, battleTag = f.battleTag, accountName = f.accountName, note = f.note or "", isFriend = true,
            friendLevel = f.title and Enum.BattleNetFriendLevel.Title or Enum.BattleNetFriendLevel.BattleTag,
            gameAccountInfo = c and { clientProgram = "WoW", isOnline = true, characterName = c.name, playerGuid = c.guid,
                characterLevel = c.level, areaName = c.area } or { clientProgram = "" } }
    end
    _G.C_BattleNet = {
        GetAccountInfoByID = function(id)
            for _, f in ipairs(W.friends) do if f.sessionID == id then return Account(f) end end
        end,
        GetFriendAccountInfo = function(i)
            local f = W.friends[i]
            return f and Account(f)
        end,
        -- A Battle.net friend playing the character with this GUID. W.bnetStrangers[guid]: a record with no
        -- BattleTag and the character's name, of an account not on the Battle.net friends list; with title, a
        -- friend in this game only (friendLevel Title).
        -- f.taglessByGUID: this lookup's record of them has no BattleTag or friend level, and the character's name.
        -- f.title: a friend in this game only, as the friends list's record says.
        GetAccountInfoByGUID = function(guid)
            for _, f in ipairs(W.friends) do
                if f.character and f.character.guid == guid then
                    local a = Account(f)
                    if f.taglessByGUID then a.battleTag, a.accountName, a.friendLevel = "", f.character.name, nil end
                    return a
                end
            end
            local c = W.bnetStrangers and W.bnetStrangers[guid]
            if c then
                return { bnetAccountID = 99, battleTag = "", accountName = c.name, note = c.note or "", isFriend = true,
                    friendLevel = c.title and Enum.BattleNetFriendLevel.Title or nil,
                    gameAccountInfo = { clientProgram = "WoW", isOnline = true, characterName = c.name, playerGuid = guid,
                        characterLevel = c.level, areaName = c.area } }
            end
        end,
    }
    _G.FRIENDS_BNET_NAME_COLOR = { GetRGB = function() return 0.510, 0.773, 1.0 end }
    _G.FRIENDS_WOW_NAME_COLOR = { GetRGB = function() return 0.996, 0.882, 0.361 end }
    _G.BNGetNumFriends = function() return #W.friends end
    _G.C_ChatInfo = {
        InChatMessagingLockdown = function() return W.lockdown == true end,
        GetChatLineSenderGUID = function(id) return W.lineGUIDs[id] end,
    }
    C_ChatInfo.RegisterAddonMessagePrefix = function() return 0 end
    -- W.sendResults: results to return for the next sends, in order (Success when empty).
    C_ChatInfo.SendAddonMessage = function(prefix, message, chatType, target)
        local result = table.remove(W.sendResults, 1) or 0
        if result == 0 then
            table.insert(W.addonOut, { prefix = prefix, message = message, chatType = chatType, target = target,
                from = W.CurrentName() })
        end
        return result
    end
    _G.C_CreatureInfo = { GetClassInfo = function(id) return ({ [1] = { classFile = "WARRIOR" }, [8] = { classFile = "MAGE" } })[id] end }
    if W.club then
        _G.C_Club = W.ClubAPI()
    else
        _G.C_Club = nil
    end
end

-- The guild's club, as far as levels need it: its members.
function W.NewGuild()
    W.club = { id = 900624845, members = {} }
    _G.C_Club = W.ClubAPI()
end

local function Copy(t)
    if type(t) ~= "table" then return t end
    local c = {}
    for k, v in pairs(t) do c[k] = Copy(v) end
    return c
end

function W.ClubAPI()
    local club = W.club
    local api = {}
    function api.GetGuildClubId() return club.id end
    function api.GetClubMembers()
        local ids = {}
        for i in ipairs(club.members or {}) do ids[#ids + 1] = i end
        return ids
    end
    function api.GetMemberInfo(_, id) return Copy((club.members or {})[id]) end
    return api
end

-- Loads the addon as the client does at login; `saved` is the ChatArchiveDB from a previous session.
function W.Login(saved)
    InstallGlobals()
    _G.ChatArchiveDB = saved
    _G.ChatArchiveFrame = nil
    _G.ChatArchiveWarningFrame = nil
    local ns = {}
    for _, file in ipairs(TocFiles()) do
        local chunk = assert(loadfile(ADDON_DIR .. "/" .. file))
        chunk("ChatArchive", ns)
    end
    W.inWorld = false
    W.Fire("ADDON_LOADED", "ChatArchive")
    W.inWorld = true
    W.Fire("PLAYER_LOGIN")
    W.Fire("PLAYER_ENTERING_WORLD", true, false)
    return ns
end

-- /reload: the client writes SavedVariables, then loads everything again.
function W.Reload()
    return W.Login(Persist(_G.ChatArchiveDB))
end

-- A nameplate appears for a unit in W.units (opts.forbidden: one the client keeps from addons); its unit
-- frame and health bar container are the parts the client builds.
-- The plate's name shows the unit's first name (opts.nameHidden: it shows none); with W.daylight Daylight UI
-- draws a plate of its own over it, with its own name. A frame passes after the plate appears.
function W.ShowPlate(unit, opts)
    opts = opts or {}
    local plate = NewObject("Frame")
    plate.UnitFrame = NewObject("Button")
    plate.UnitFrame.HealthBarsContainer = NewObject("Frame")
    plate.UnitFrame.name = NewObject("FontString")
    local first = W.units[unit] and W.units[unit].name
    plate.UnitFrame.name:SetText(type(first) == "string" and first or "")
    if opts.nameHidden then plate.UnitFrame.name:Hide() end
    if W.daylight then
        local own = NewObject("Frame")
        own.name = NewObject("FontString")
        own.name:SetText(plate.UnitFrame.name:GetText())
        W.daylightPlates[unit] = own
    end
    W.forbiddenPlates[unit] = opts.forbidden or nil
    -- opts.reuse: the game's plate to show the unit on, as the game reuses its plates; opts.poisons: it
    -- carries a unit addons may not touch, so what is put on it turns forbidden.
    if opts.reuse then plate = opts.reuse end
    plate.poisons = opts.poisons or nil
    if opts.poisons then
        -- Everything already on the plate turns forbidden with it.
        local function on(o)
            local up = rawget(o, "parent")
            while type(up) == "table" do
                if up == plate then return true end
                up = rawget(up, "parent")
            end
        end
        for _, o in ipairs(frames) do if on(o) then o.forbidden = true end end
    end
    W.plates[unit] = plate
    W.Fire("NAME_PLATE_UNIT_ADDED", unit)
    W.FlushTimers()
    return plate
end

function W.HidePlate(unit)
    W.Fire("NAME_PLATE_UNIT_REMOVED", unit)
    W.plates[unit] = nil
end

-- The frame the addon put on a unit's nameplate, if one is shown.
function W.PlateMark(unit)
    local plate = W.plates[unit]
    for _, o in ipairs(frames) do
        if plate and o.kind == "Frame" and o.parent == plate and o.shown then return o end
    end
end

-- The icon files shown on a unit's nameplate, by what the addon drew on it.
function W.PlateIcons(unit)
    local plate, out = W.plates[unit], {}
    if not plate then return out end
    for _, o in ipairs(frames) do
        local holder = o.parent
        if o.kind == "Texture" and o.shown and holder and holder.shown and holder.parent == plate then
            out[#out + 1] = (o.file or ""):match("([^\\]+)$")
        end
    end
    table.sort(out)
    return out
end

-- CHAT_MSG_* with the payload positions the client uses.
function W.Chat(event, text, sender, opts)
    opts = opts or {}
    W.Fire("CHAT_MSG_" .. event, text, sender, "", opts.channelName or "", "", "", opts.zoneChannelID or 0,
        opts.channelIndex or 0, opts.channelBaseName or "", 0, opts.lineID or 1, opts.guid or "", opts.bnSenderID or 0)
end

function W.Slash(msg) SlashCmdList.CHATARCHIVE(msg) end

-- The group warnings ChatArchive has shown on its own warning frame.
-- Every object made since login, for tests that read all of them.
function W.Objects() return frames end

function W.Warnings()
    local frame = _G.ChatArchiveWarningFrame
    return frame and frame.Text.history or {}
end

local MenuRoot
function MenuRoot(items)
    local root = {}
    -- A button returns its description, whose own buttons make a submenu (item.children).
    local function add(text, isSelected, onSelect, data)
        local item = {
            text = text,
            selected = isSelected and isSelected(data) or false,
            -- input: the menu's { buttonName } of the click, a left one when left out.
            choose = function(input) return onSelect and onSelect(data, input or { buttonName = "LeftButton" }) end,
            children = {},
        }
        table.insert(items, item)
        local description = MenuRoot(item.children)
        function description:AddInitializer(f) item.initializer = f end
        function description:AddResetter(f) item.resetter = f end
        function description:SetTooltip(f) item.tooltip = f end
        function description:DeactivateSubmenu() item.submenuDeactivated = true end
        function description:ForceOpenSubmenu() item.submenuOpened = true end
        return description
    end
    function root:CreateRadio(text, isSelected, onSelect, data) return add(text, isSelected, onSelect, data) end
    function root:CreateCheckbox(text, isSelected, onSelect, data) return add(text, isSelected, onSelect, data) end
    function root:CreateButton(text, onClick) return add(text, nil, onClick) end
    function root:CreateTitle(text) table.insert(items, { text = text, title = true }) end
    function root:CreateDivider() items.dividers = (items.dividers or 0) + 1 end
    return root
end

-- Opens a dropdown's menu: its entries as { text, selected, choose }.
function W.Menu(dropdown)
    local items = {}
    dropdown.menuGenerator(dropdown, MenuRoot(items))
    return items
end

-- The context menu last opened with MenuUtil.CreateContextMenu, as { text, choose } entries.
function W.ContextMenu()
    local items = {}
    W.contextMenu.generator(W.contextMenu.owner, MenuRoot(items))
    return items
end

-- A Blizzard unit popup menu (tag "MENU_UNIT_FRIEND" ...) as addons see it: the entries they added.
function W.UnitMenu(tag, contextData)
    local items = {}
    local root = MenuRoot(items)
    for _, cb in ipairs(W.menuMods[tag] or {}) do cb(nil, root, contextData) end
    return items
end

-- The sender name the chat frame shows after the addon filters (Blizzard's ProcessSenderNameFilters).
function W.ChatName(event, decorated, sender, guid, lineID, bnSenderID)
    for _, cb in ipairs(W.senderFilters) do
        local ok, out = pcall(cb, event, decorated, "text", sender, "", "", "", "", 0, 0, "", 0, lineID or 0, guid, bnSenderID)
        if ok and out ~= nil then decorated = out end
    end
    return decorated
end

function W.Choose(dropdown, text)
    for _, item in ipairs(W.Menu(dropdown)) do
        if item.text == text then return item.choose() end
    end
    error("no menu entry " .. text)
end

-- Lines shown in the archive window after pending searches finish.
function W.Lines()
    W.FlushTimers()
    local out = {}
    for _, m in ipairs(ChatArchiveFrame.Results.messages) do out[#out + 1] = m.text end
    return out
end

return W
