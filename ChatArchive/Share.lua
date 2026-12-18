local _, ns = ...

local L = ns.L
local Store = ns.Store
local Social = ns.Social
local Share = {}
ns.Share = Share

-- Sharing list entries with another player who runs ChatArchive, over addon whispers.
--
-- The sender serialises the chosen entries and notes (CBOR, deflated, base64), splits them into parts and
-- whispers them; the receiver reassembles them, shows what came in its own window, and on yes merges
-- them into the lists, then answers yes or no. Every note keeps the character that wrote it, through
-- any number of hands; the receiver also notes who passed it on (`via`). A note already held (same
-- writer, time and text) is not added twice.
--
-- Messages: "S:<id>:<part>:<parts>:<data>" carries a share; "R:<id>:<1|0|2>" answers it (yes, no, busy).

local PREFIX = "ChatArchive"
local PART_SIZE = 230                 -- an addon message is at most 255 bytes, header included
local PACE, RETRY = 0.25, 1.0
local MAX_PARTS = 60                  -- about 14 KB on the wire
local MAX_PLAIN = 200 * 1024          -- refused above this once inflated: a small deflate can unpack huge
local STALE = 60                      -- seconds without a part before a half-received share is dropped
local ANSWER_WAIT = 180               -- seconds after the last part to wait for the other player's answer
local COOLDOWN = 60                   -- seconds a declined sender's shares are ignored
local MAX_OFFERS = 5                  -- shares waiting for an answer, from different players
local KINDS = { "good", "note", "black" }
local KIND_SET = { black = true, good = true, note = true }
-- Both ends use these: the sender refuses what the receiver would drop.
local LIMITS = { entries = 300, notes = 200, chars = 500, bytes = 2048, name = 64 }

local function IsSecret(v) return issecretvalue ~= nil and issecretvalue(v) == true end

local function Say(text)
    print(L.MESSAGE:format("|cff33ff99" .. L.TITLE .. "|r", text))
end

-- Payload ------------------------------------------------------------------------------------------

-- Names also become link fields (player:Name:...), so no colons.
local function CleanName(name)
    name = Social.CleanText(name, LIMITS.name, LIMITS.name * 4)
    if not name or name:find(":", 1, true) then return nil end
    return name
end

local function CleanGUID(guid)
    if type(guid) == "string" and #guid <= 40 and guid:match("^Player%-%d+%-%x+$") then return guid end
    return nil
end

-- The chosen entries as plain tables: selection[kind][key] = { [note table] = true }. Only the players and
-- the notes' text travel; the receiver credits them to the sender.
function Share.Build(selection)
    local payload = { v = 1, entries = {} }
    for _, kind in ipairs(KINDS) do
        for key, notes in pairs(selection[kind] or {}) do
            local entry = Store.List(kind)[key]
            if entry then
                local out = { k = kind, n = key, g = entry.guid, notes = {} }
                for _, note in ipairs(entry.notes) do
                    if notes[note] then out.notes[#out.notes + 1] = { t = note.text } end
                end
                table.insert(payload.entries, out)
            end
        end
    end
    return payload
end

-- Why the receiver would refuse part of a payload, or nil: checked before sending.
local function TooMuch(payload)
    if #payload.entries > LIMITS.entries then return L.SHARE_TOO_MANY_PLAYERS:format(LIMITS.entries) end
    for _, entry in ipairs(payload.entries) do
        if #entry.notes > LIMITS.notes then return L.SHARE_TOO_MANY_NOTES:format(entry.n, LIMITS.notes) end
    end
    return nil
end

local function Encode(payload)
    return C_EncodingUtil.EncodeBase64(C_EncodingUtil.CompressString(C_EncodingUtil.SerializeCBOR(payload)))
end

-- The payload from another player, checked field by field and read for players and text alone; nil when
-- it is not one.
local function Decode(data)
    local ok, payload = pcall(function()
        local plain = C_EncodingUtil.DecompressString(C_EncodingUtil.DecodeBase64(data))
        if type(plain) ~= "string" or #plain > MAX_PLAIN then return nil end
        return C_EncodingUtil.DeserializeCBOR(plain)
    end)
    if not ok or type(payload) ~= "table" or type(payload.entries) ~= "table" then return nil end
    local entries = {}
    for i, raw in ipairs(payload.entries) do
        if i > LIMITS.entries then break end
        local name = type(raw) == "table" and CleanName(raw.n)
        if name and KIND_SET[raw.k] then
            local entry = { kind = raw.k, name = name, guid = CleanGUID(raw.g), notes = {} }
            for j, note in ipairs(type(raw.notes) == "table" and raw.notes or {}) do
                if j > LIMITS.notes then break end
                local text = type(note) == "table" and Social.CleanText(note.t, LIMITS.chars, LIMITS.bytes)
                if text then entry.notes[#entry.notes + 1] = { text = text } end
            end
            entries[#entries + 1] = entry
        end
    end
    return #entries > 0 and entries or nil
end

-- "Blacklist 2 (3 notes), good deeds 1 (1 note)".
local function Summary(entries)
    local people, notes = {}, {}
    for _, entry in ipairs(entries) do
        people[entry.kind] = (people[entry.kind] or 0) + 1
        notes[entry.kind] = (notes[entry.kind] or 0) + #entry.notes
    end
    local parts = {}
    for _, kind in ipairs(KINDS) do
        if people[kind] then parts[#parts + 1] = L.SHARE_COUNT:format(L[Social.KindTab(kind)], people[kind], notes[kind]) end
    end
    return table.concat(parts, L.SEPARATOR)
end

-- On Forever names compare loosely: a reply may spell the name with "-" where the sender typed a space,
-- or carry the first name alone. On realm clients both are full "Name-Realm" names.
local function SameName(a, b)
    if Store.RealmNames() then return Store.FullName(a):lower() == Store.FullName(b):lower() end
    a, b = a:gsub("[%s%-]", ""):lower(), b:gsub("[%s%-]", ""):lower()
    return a == b or a:sub(1, #b) == b or b:sub(1, #a) == a
end

-- Sending ----------------------------------------------------------------------------------------

local queue, sending = {}, false
local waiting = {}    -- id -> recipient, from the last part sent until their answer

local function NewId()
    return ("%x%04x"):format(time() % 0x100000, math.random(0, 0xffff))
end

local RESULT = Enum and Enum.SendAddonMessageResult or {}

local function WaitForAnswer(id, target)
    waiting[id] = target
    C_Timer.After(ANSWER_WAIT, function()
        if waiting[id] then
            waiting[id] = nil
            Say(L.SHARE_NO_ANSWER:format(target))
        end
    end)
end

local function Pump()
    local item = queue[1]
    if not item then sending = false return end
    sending = true
    local result = C_ChatInfo.SendAddonMessage(PREFIX, item.message, "WHISPER", item.target)
    if result == RESULT.AddonMessageThrottle or result == RESULT.ChannelThrottle then
        C_Timer.After(RETRY, Pump)
        return
    end
    table.remove(queue, 1)
    if result ~= nil and result ~= true and result ~= (RESULT.Success or 0) then
        -- Drop the rest of this share; say why once.
        for i = #queue, 1, -1 do
            if queue[i].id == item.id then table.remove(queue, i) end
        end
        local reason = result == RESULT.AddOnMessageLockdown and L.SHARE_FAIL_LOCKDOWN
            or result == RESULT.TargetOffline and L.SHARE_FAIL_OFFLINE or L.SHARE_FAIL_GENERIC
        Say(L.SHARE_FAILED:format(item.target, reason))
    elseif item.last then
        Say(L.SHARE_SENT:format(item.target))
        WaitForAnswer(item.id, item.target)
    end
    if #queue > 0 then C_Timer.After(PACE, Pump) else sending = false end
end

local function Enqueue(target, id, message, last)
    queue[#queue + 1] = { target = target, id = id, message = message, last = last }
end

local function Start()
    if not sending then Pump() end
end

-- Sends the chosen entries to a player; false and a reason when it cannot.
function Share.Send(target, selection)
    local payload = Share.Build(selection)
    if #payload.entries == 0 then return false, L.SHARE_NOTHING end
    local problem = TooMuch(payload)
    if problem then return false, problem end
    local data = Encode(payload)
    local total = math.ceil(#data / PART_SIZE)
    if total > MAX_PARTS then return false, L.SHARE_TOO_BIG end
    local id = NewId()
    -- Every part is queued before the first goes out, so a refusal drops the whole share.
    for i = 1, total do
        local part = data:sub((i - 1) * PART_SIZE + 1, i * PART_SIZE)
        Enqueue(target, id, ("S:%s:%d:%d:%s"):format(id, i, total, part), i == total)
    end
    Start()
    return true
end

-- Receiving --------------------------------------------------------------------------------------

local incoming = {}   -- sender .. ":" .. id -> { parts, count, total, last }
local offers = {}     -- shares waiting for the player's answer, first shown
local asking = {}     -- sender -> true while one of their shares waits
local resting = {}    -- sender -> time their last share was declined

local function Answer(target, id, code)
    Enqueue(target, id .. ":answer", ("R:%s:%d"):format(id, code))
    Start()
end

local ShowOffer

local function Finish(offer, yes)
    table.remove(offers, 1)
    asking[offer.sender] = nil
    if yes then
        local counts = Social.Import(offer.entries, offer.sender)
        Say(L.SHARE_IMPORTED:format(offer.sender, counts.entries, counts.notes))
    else
        resting[offer.sender] = time()
    end
    Answer(offer.sender, offer.id, yes and 1 or 0)
    ShowOffer()
end

function Share.Accept() if offers[1] then Finish(offers[1], true) end end
function Share.Decline() if offers[1] then Finish(offers[1], false) end end

local function Received(sender, id, entries)
    asking[sender] = true
    table.insert(offers, { sender = sender, id = id, entries = entries })
    if #offers == 1 then ShowOffer() end
end

-- One share per sender at a time, a few at most overall, none from the blacklisted or from a sender
-- declined a moment ago: no stream of windows from anyone.
local function Refuse(sender, id)
    if Social.Lookup("black", sender) then return true end
    if resting[sender] and time() - resting[sender] < COOLDOWN then return true end
    if asking[sender] or #offers >= MAX_OFFERS then
        Answer(sender, id, 2)
        return true
    end
    return false
end

local function OnPart(sender, id, index, total, chunk)
    if total < 1 or total > MAX_PARTS or index < 1 or index > total then return end
    local key = sender .. ":" .. id
    local share = incoming[key]
    if not share then
        if Refuse(sender, id) then return end
        share = { parts = {}, count = 0, total = total, last = time() }
        incoming[key] = share
        local function Expire()
            if incoming[key] ~= share then return end
            if time() - share.last >= STALE then incoming[key] = nil else C_Timer.After(STALE, Expire) end
        end
        C_Timer.After(STALE, Expire)
    end
    if share.total ~= total or share.parts[index] then return end
    share.parts[index] = chunk
    share.count = share.count + 1
    share.last = time()
    if share.count < total then return end
    incoming[key] = nil
    local entries = Decode(table.concat(share.parts))
    if entries then
        Received(sender, id, entries)
    else
        resting[sender] = time()
        Say(L.SHARE_UNREADABLE:format(sender))
    end
end

local function OnAnswer(sender, id, code)
    local target = waiting[id]
    if not target or not SameName(sender, target) then return end
    waiting[id] = nil
    local text = code == 1 and L.SHARE_ACCEPTED or code == 2 and L.SHARE_BUSY or L.SHARE_DECLINED
    Say(text:format(sender))
end

local function OnMessage(prefix, text, channel, sender)
    if IsSecret(prefix) or IsSecret(text) or IsSecret(channel) or IsSecret(sender) then return end
    if prefix ~= PREFIX or channel ~= "WHISPER" or type(text) ~= "string" or type(sender) ~= "string" then return end
    sender = Store.FullName(sender)
    local kind, rest = text:match("^(%u):(.*)$")
    if kind == "S" then
        local id, index, total, chunk = rest:match("^(%x+):(%d+):(%d+):(.*)$")
        if id and #id <= 9 then OnPart(sender, id, tonumber(index), tonumber(total), chunk) end
    elseif kind == "R" then
        local id, code = rest:match("^(%x+):([012])$")
        if id then OnAnswer(sender, id, tonumber(code)) end
    end
end

-- The offer window: what a share holds, read before it is merged. ChatArchive's own frame rather than
-- a StaticPopup, so shares can never take the few popup slots the game needs (a resurrection, say).

local offerFrame

local function OfferLines(entries)
    local lines = {}
    for _, entry in ipairs(entries) do
        local texts = {}
        for i = #entry.notes, 1, -1 do texts[#texts + 1] = entry.notes[i].text end
        local body = #texts > 0 and table.concat(texts, L.NOTES_SEPARATOR) or L.NO_NOTE
        lines[#lines + 1] = L.SHARE_OFFER_LINE:format(L[Social.KindTab(entry.kind)], entry.name, body)
    end
    return lines
end

local function BuildOffer()
    offerFrame = CreateFrame("Frame", "ChatArchiveShareOffer", UIParent, "ButtonFrameTemplate")
    if ButtonFrameTemplate_HidePortrait then ButtonFrameTemplate_HidePortrait(offerFrame) end
    if offerFrame.Inset then offerFrame.Inset:Hide() end
    offerFrame:SetSize(460, 320)
    offerFrame:SetPoint("CENTER", 0, 60)
    offerFrame:SetFrameStrata("DIALOG")
    offerFrame:SetToplevel(true)
    offerFrame:SetMovable(true)
    offerFrame:EnableMouse(true)
    offerFrame:RegisterForDrag("LeftButton")
    offerFrame:SetScript("OnDragStart", offerFrame.StartMoving)
    offerFrame:SetScript("OnDragStop", offerFrame.StopMovingOrSizing)
    offerFrame:SetClampedToScreen(true)

    offerFrame.Summary = offerFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    offerFrame.Summary:SetPoint("TOPLEFT", 20, -34)
    offerFrame.Summary:SetPoint("RIGHT", -20, 0)
    offerFrame.Summary:SetJustifyH("LEFT")

    -- Plain text: nothing in another player's share is clickable.
    local preview = CreateFrame("ScrollingMessageFrame", nil, offerFrame)
    preview:SetPoint("TOPLEFT", 20, -60)
    preview:SetPoint("BOTTOMRIGHT", -20, 48)
    preview:SetFontObject(ChatFontNormal)
    preview:SetJustifyH("LEFT")
    preview:SetFading(false)
    preview:SetMaxLines(LIMITS.entries)
    preview:EnableMouseWheel(true)
    preview:SetScript("OnMouseWheel", function(self, delta) if delta > 0 then self:ScrollUp() else self:ScrollDown() end end)
    offerFrame.Preview = preview

    local decline = CreateFrame("Button", nil, offerFrame, "UIPanelButtonTemplate")
    decline:SetSize(96, 22)
    decline:SetPoint("BOTTOMRIGHT", -18, 16)
    decline:SetText(L.SHARE_DECLINE)
    decline:SetScript("OnClick", Share.Decline)
    local accept = CreateFrame("Button", nil, offerFrame, "UIPanelButtonTemplate")
    accept:SetSize(96, 22)
    accept:SetPoint("RIGHT", decline, "LEFT", -8, 0)
    accept:SetText(L.SHARE_ACCEPT)
    accept:SetScript("OnClick", Share.Accept)
    offerFrame.Accept, offerFrame.Decline = accept, decline

    -- Closing the window (its X, or Escape) is a no.
    offerFrame:SetScript("OnHide", function() if offers[1] then Share.Decline() end end)
    tinsert(UISpecialFrames, "ChatArchiveShareOffer")
    offerFrame:Hide()
    ns.UI.Skin(offerFrame)
end

function ShowOffer()
    local offer = offers[1]
    if not offerFrame then BuildOffer() end
    if not offer then
        offerFrame:Hide()
        return
    end
    if offerFrame.SetTitle then offerFrame:SetTitle(L.SHARE_OFFER_TITLE:format(offer.sender)) end
    offerFrame.Summary:SetText(Summary(offer.entries))
    ns.UI.ChatFont(offerFrame.Preview)
    offerFrame.Preview:Clear()
    for _, line in ipairs(OfferLines(offer.entries)) do offerFrame.Preview:AddMessage(line) end
    offerFrame.Preview:ScrollToTop()
    offerFrame:Show()
end

-- The share window -------------------------------------------------------------------------------

local ROW_HEIGHT, WIDTH, HEIGHT = 22, 480, 460
local window
local selection = { black = {}, good = {}, note = {} }

local function SetPerson(kind, key, on)
    local entry = Store.List(kind)[key]
    if not on or not entry then
        selection[kind][key] = nil
        return
    end
    local notes = {}
    for _, note in ipairs(entry.notes) do notes[note] = true end
    selection[kind][key] = notes
end

local function SetNote(kind, key, note, on)
    local notes = selection[kind][key]
    if on then
        if not notes then notes = {}; selection[kind][key] = notes end
        notes[note] = true
    elseif notes then
        notes[note] = nil
    end
end

-- The first `count` characters (not bytes) of a UTF-8 text.
local function Truncate(text, count)
    local n, cut = 0, nil
    for start in text:gmatch("()[%z\1-\127\194-\244][\128-\191]*") do
        n = n + 1
        if n > count then cut = start break end
    end
    return cut and (text:sub(1, cut - 1) .. "…") or text
end

local function NoteLabel(note)
    return "|cff808080" .. Social.NoteByText(note, L.DAY, true) .. "|r " .. Truncate(note.text, 40)
end

-- Rows: a header per list, a row per player, a row per note. Rows hold the note tables themselves, so
-- a list changing under the window never shifts what is ticked.
local function Rows()
    local rows = {}
    for _, kind in ipairs(KINDS) do
        local entries = Social.Entries(kind)
        rows[#rows + 1] = { header = true, kind = kind, label = L.SHARE_SECTION:format(L[Social.KindTab(kind)], #entries) }
        for _, item in ipairs(entries) do
            rows[#rows + 1] = { kind = kind, key = item.name,
                label = L.SHARE_PERSON:format(item.name, #item.entry.notes) }
            for i = #item.entry.notes, 1, -1 do
                local note = item.entry.notes[i]
                rows[#rows + 1] = { kind = kind, key = item.name, note = note, label = NoteLabel(note) }
            end
        end
    end
    return rows
end

local Refresh

local function OnRowClick(self)
    local row = self.row
    local on = self:GetChecked() and true or false
    if row.header then
        for key in pairs(Store.List(row.kind)) do SetPerson(row.kind, key, on) end
    elseif row.note then
        SetNote(row.kind, row.key, row.note, on)
    else
        SetPerson(row.kind, row.key, on)
    end
    Refresh()
end

function Refresh()
    local rows = Rows()
    local made = false
    for i, row in ipairs(rows) do
        local widget = window.widgets[i]
        if not widget then
            made = true
            widget = CreateFrame("CheckButton", nil, window.Content, "UICheckButtonTemplate")
            widget:SetSize(20, 20)
            widget.label = widget.Text or widget:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
            widget.label:SetPoint("LEFT", widget, "RIGHT", 2, 0)
            widget:SetScript("OnClick", OnRowClick)
            window.widgets[i] = widget
        end
        widget.row = row
        widget:ClearAllPoints()
        widget:SetPoint("TOPLEFT", row.header and 0 or (row.note and 40 or 20), -(i - 1) * ROW_HEIGHT)
        widget.label:SetText(row.label)
        local chosen = selection[row.kind]
        local checked
        if row.header then
            checked = next(Store.List(row.kind)) ~= nil
            for key in pairs(Store.List(row.kind)) do
                if not chosen[key] then checked = false end
            end
        elseif row.note then
            checked = chosen[row.key] ~= nil and chosen[row.key][row.note] == true
        else
            checked = chosen[row.key] ~= nil
        end
        widget:SetChecked(checked)
        widget:Show()
    end
    for i = #rows + 1, #window.widgets do window.widgets[i]:Hide() end
    window.Content:SetHeight(math.max(1, #rows * ROW_HEIGHT))
    if made then ns.UI.Skin(window) end
end

-- Lists changed (an edit, a removal, an accepted share): the open window shows them as they are now.
function Share.OnListsChanged()
    if window and window:IsShown() then Refresh() end
end

local function Build()
    window = CreateFrame("Frame", "ChatArchiveShareFrame", UIParent, "ButtonFrameTemplate")
    if ButtonFrameTemplate_HidePortrait then ButtonFrameTemplate_HidePortrait(window) end
    if window.Inset then window.Inset:Hide() end
    window:SetSize(WIDTH, HEIGHT)
    window:SetPoint("CENTER")
    window:SetFrameStrata("DIALOG")
    window:SetToplevel(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    window:SetClampedToScreen(true)
    if window.SetTitle then window:SetTitle(L.SHARE_TITLE) end
    tinsert(UISpecialFrames, "ChatArchiveShareFrame")
    window.widgets = {}

    local label = window:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    label:SetPoint("TOPLEFT", 20, -36)
    label:SetText(L.SHARE_TO)
    local recipient = CreateFrame("EditBox", nil, window, "InputBoxTemplate")
    recipient:SetSize(220, 22)
    recipient:SetAutoFocus(false)
    recipient:SetPoint("LEFT", label, "RIGHT", 12, 0)
    recipient:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    window.Recipient = recipient

    local note = window:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    note:SetPoint("TOPLEFT", 20, -62)
    note:SetPoint("RIGHT", -20, 0)
    note:SetJustifyH("LEFT")
    note:SetText(L.SHARE_NOTE)

    local scroll = CreateFrame("ScrollFrame", nil, window, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 16, -84)
    scroll:SetPoint("BOTTOMRIGHT", -36, 48)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(WIDTH - 60, 1)
    scroll:SetScrollChild(content)
    window.Content = content

    window.Status = window:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    window.Status:SetPoint("BOTTOMLEFT", 20, 20)

    local cancel = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
    cancel:SetSize(90, 22)
    cancel:SetPoint("BOTTOMRIGHT", -18, 16)
    cancel:SetText(L.CANCEL)
    cancel:SetScript("OnClick", function() window:Hide() end)
    local send = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
    send:SetSize(90, 22)
    send:SetPoint("RIGHT", cancel, "LEFT", -8, 0)
    send:SetText(L.SHARE_SEND)
    window.Send = send
    send:SetScript("OnClick", function()
        local target = Store.FullName((recipient:GetText() or ""):gsub("%s+", " "):match("^%s*(.-)%s*$"))
        if target == "" or target == Store.PlayerName() then
            window.Status:SetText("|cffff4040" .. L.SHARE_NEED_TARGET .. "|r")
            return
        end
        local ok, problem = Share.Send(target, selection)
        if not ok then
            window.Status:SetText("|cffff4040" .. problem .. "|r")
            return
        end
        window:Hide()
    end)
    window:Hide()
    ns.UI.Skin(window)
end

-- opts: recipient (prefilled), select = { kind = key } (players chosen up front, all their notes).
function Share.Open(opts)
    opts = opts or {}
    if not window then Build() end
    selection = { black = {}, good = {}, note = {} }
    for kind, key in pairs(opts.select or {}) do SetPerson(kind, key, true) end
    window.Recipient:SetText(opts.recipient or "")
    window.Status:SetText("")
    Refresh()
    window:Show()
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("CHAT_MSG_ADDON")
frame:SetScript("OnEvent", function(_, _, ...) OnMessage(...) end)
if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(PREFIX) end
