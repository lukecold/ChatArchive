local _, ns = ...

local L = ns.L
local Store = ns.Store
local Query = ns.Query
local UI = {}
ns.UI = UI

local MAX_SHOWN = 3000

local frame
local selectedChannels = {}
local selectedCharacter
local currentFilter

local function SetBoxHint(box, hint)
    local label = box:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    label:SetPoint("LEFT", 2, 0)
    label:SetText(hint)
    box.hint = label
    local function Update() label:SetShown(box:GetText() == "" and not box:HasFocus()) end
    box:HookScript("OnTextChanged", Update)
    box:HookScript("OnEditFocusGained", Update)
    box:HookScript("OnEditFocusLost", Update)
end

local function NewBox(parent, width, hint)
    local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    box:SetSize(width, 22)
    box:SetAutoFocus(false)
    SetBoxHint(box, hint)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus(); UI.Refresh() end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    return box
end

local function SortedChannels()
    local list = {}
    for name in pairs(Store.Settings().knownChannels) do list[#list + 1] = name end
    table.sort(list)
    return list
end

-- "Channel: all", "Channel: Trade" or "Channel: 2 picked", so the button reads as the filter it is.
local function UpdateChannelText()
    local keys = {}
    for key in pairs(selectedChannels) do keys[#keys + 1] = key end
    local shown = L.CHANNEL_ALL
    if #keys == 1 then
        shown = keys[1]:sub(1, 1) == "#" and keys[1]:sub(2) or Query.CategoryLabel(keys[1])
    elseif #keys > 1 then
        shown = L.CHANNELS_COUNT:format(#keys)
    end
    if frame.Channels.SetText then frame.Channels:SetText(L.CHANNEL_FILTER:format(shown)) end
end

local function Toggle(key)
    selectedChannels[key] = not selectedChannels[key] or nil
    UpdateChannelText()
    UI.Refresh()
    return MenuResponse and MenuResponse.Refresh
end

-- A channel's name clicked in a result: that channel alone, or every channel again when it already was.
local function OnlyChannel(name)
    local key, n = "#" .. name, 0
    for _ in pairs(selectedChannels) do n = n + 1 end
    local alone = n == 1 and selectedChannels[key]
    wipe(selectedChannels)
    if not alone then selectedChannels[key] = true end
    UpdateChannelText()
    UI.Refresh()
end

local function ChannelMenu(_, root)
    root:CreateButton(L.ALL_CHANNELS, function()
        wipe(selectedChannels)
        UpdateChannelText()
        UI.Refresh()
    end)
    root:CreateDivider()
    for _, cat in ipairs(Store.CATEGORIES) do
        root:CreateCheckbox(Query.CategoryLabel(cat), function() return selectedChannels[cat] == true end, function() return Toggle(cat) end)
    end
    local channels = SortedChannels()
    if #channels > 0 then
        root:CreateDivider()
        for _, name in ipairs(channels) do
            local key = "#" .. name
            root:CreateCheckbox(name, function() return selectedChannels[key] == true end, function() return Toggle(key) end)
        end
    end
end

local function IsCharacter(name) return selectedCharacter == name end

local function SelectCharacter(name)
    selectedCharacter = name
    UI.Refresh()
end

local function TakeRightClicks(button) button:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
local function LeftClicksOnly(button) button:RegisterForClicks("LeftButtonUp") end
local function ForgetHint(tooltip) tooltip:AddLine(L.FORGET_HINT, 1, 1, 1, true) end

-- Whose chat to show: one character of the account at a time, the logged-in one unless picked. Any other one
-- has its actions (deleting it, CHATARCHIVE_FORGET) in a submenu that a right-click opens beside it, the menu
-- staying open. The menu's buttons are shared with every other menu, so one takes right-clicks only while it
-- shows a character here.
local function CharacterMenu(_, root)
    for _, name in ipairs(Store.Characters()) do
        local radio
        radio = root:CreateRadio(name, IsCharacter, function(_, input)
            if input and input.buttonName == "RightButton" then
                radio:ForceOpenSubmenu()
                return MenuResponse.Open
            end
            SelectCharacter(name)
        end, name)
        if name ~= Store.PlayerName() then
            radio:CreateButton(L.FORGET_ACTION, function() StaticPopup_Show("CHATARCHIVE_FORGET", name, nil, name) end)
            radio:DeactivateSubmenu()
            radio:AddInitializer(TakeRightClicks)
            radio:AddResetter(LeftClicksOnly)
            radio:SetTooltip(ForgetHint)
        end
    end
end

-- Links whose click only whispers, opens a menu or tooltip, or starts typing in a channel. The rest
-- (community invites, group finder, talents, store, calendar ...) open protected Blizzard panels, which the
-- client refuses from addon code with an "only available to the Blizzard UI" dialog.
local SAFE_LINKS = {
    player = true, BNplayer = true, item = true, spell = true, quest = true, achievement = true,
    enchant = true, talent = true, currency = true, battlepet = true, battlePetAbil = true,
    transmogappearance = true, transmogillusion = true, transmogset = true, keystone = true,
    instancelock = true, channel = true, icon = true, azessence = true, mount = true, conduit = true,
}

-- Links whose plain click only shows ItemRefTooltip. SetItemRef would get there through ShowUIPanel,
-- which addon code may not call in combat ("Interface action failed because of an AddOn").
local TOOLTIP_LINKS = {
    item = true, spell = true, quest = true, achievement = true, enchant = true, talent = true,
    currency = true, instancelock = true, keystone = true, azessence = true, mount = true, conduit = true,
}

local CHANNEL_LINK = Query.CHANNEL_LINK:sub(3)   -- the link as a click hands it over, without "|H"

local function OnHyperlinkClick(_, link, text, button)
    if link:sub(1, #CHANNEL_LINK) == CHANNEL_LINK then return OnlyChannel(link:sub(#CHANNEL_LINK + 1)) end
    local linkType = link:match("^([^:]+)")
    local name, guid = nil, nil
    if linkType == "player" then name, guid = ns.Social.ParsePlayerLink(link) end
    if guid and button == "RightButton" and not IsModifiedClick() and UnitPopup_OpenMenu then
        -- The menu SetItemRef's player handler opens, plus the line's GUID, so the menu (and a blacklist or
        -- note made from it) knows exactly which player spoke. FriendsFrame_ShowDropdown is not used:
        -- classic clients take one more argument before the GUID.
        UnitPopup_OpenMenu("FRIEND", { name = name, chatTarget = name, chatFrame = DEFAULT_CHAT_FRAME,
            ownerFrame = DEFAULT_CHAT_FRAME, guid = guid })
    elseif TOOLTIP_LINKS[linkType] and not IsModifiedClick() and ItemRefTooltip then
        if not ItemRefTooltip:IsShown() then ItemRefTooltip:SetOwner(UIParent, "ANCHOR_PRESERVE") end
        -- Classic clients' ItemRefTooltip has no ItemRefSetHyperlink.
        if ItemRefTooltip.ItemRefSetHyperlink then
            ItemRefTooltip:ItemRefSetHyperlink(link)
        else
            ItemRefTooltip:SetHyperlink(link)
        end
    elseif SAFE_LINKS[linkType] then
        -- The default chat frame owns an edit box; passing this frame would make SendTell index a nil editBox.
        SetItemRef(link, text, button, DEFAULT_CHAT_FRAME)
    else
        -- Shown again in the chat frame, where Blizzard's own click handler can open it.
        DEFAULT_CHAT_FRAME:AddMessage(L.MESSAGE:format("|cff33ff99" .. L.TITLE .. "|r", L.LINK_IN_CHAT .. text))
    end
end

local TOOLTIP_TYPES = {
    item = true, spell = true, quest = true, achievement = true, enchant = true, talent = true,
    currency = true, battlepet = true, mount = true, instancelock = true, keystone = true, transmogappearance = true,
}

local function OnHyperlinkEnter(self, link)
    local linkType = link:match("^(%a+):")
    if linkType == "player" or linkType == "BNplayer" then return ns.Social.ShowLinkTooltip(self, link) end
    if not TOOLTIP_TYPES[linkType] then return end
    GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
    if pcall(GameTooltip.SetHyperlink, GameTooltip, link) then
        GameTooltip:Show()
    else
        GameTooltip:Hide()
    end
end

local function ReadFields()
    return {
        text = frame.Text:GetText(),
        sender = frame.Sender:GetText(),
        from = frame.From:GetText(),
        to = frame.To:GetText(),
        channels = next(selectedChannels) and CopyTable(selectedChannels) or nil,
        recorder = Store.Intern(selectedCharacter or Store.PlayerName()),
        scopes = Store.ScopeIdsOf(selectedCharacter or Store.PlayerName()),
    }
end

local shownRows = {}   -- the archive row of each line in the results, oldest first
local anchorRow        -- the row to keep in view when the search refreshing now was cleared

-- Which of the results' lines is at the middle of what they show now.
local function MiddleIndex()
    local box, n = frame.Results, #shownRows
    local k = n - box:GetScrollOffset() - math.floor(box:GetNumVisibleLines() / 2)
    return math.max(1, math.min(n, k))
end

-- The row at the middle of what the results show now.
local function MiddleRow()
    if #shownRows == 0 then return nil end
    return shownRows[MiddleIndex()]
end

-- Copying: the results can't be selected, so their lines open as plain text in a box of their own. ---------

local COPY_LINES = 500   -- most lines the box takes, around the one in view
local copyFrame

-- A line as it reads: no colours, marks, textures or atlases, links as their words.
local function PlainText(text)
    text = text:gsub("||", "\1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]*:", ""):gsub("|r", "")
        :gsub("|H.-|h(.-)|h", "%1"):gsub(" ?|T.-|t", ""):gsub(" ?|A.-|a", ""):gsub("|K.-|k", "")
    return (text:gsub("\1", "|"))
end

local function BuildCopy()
    local width, height = 640, 420
    copyFrame = CreateFrame("Frame", "ChatArchiveCopyFrame", UIParent, "ButtonFrameTemplate")
    if ButtonFrameTemplate_HidePortrait then ButtonFrameTemplate_HidePortrait(copyFrame) end
    if copyFrame.Inset then copyFrame.Inset:Hide() end
    copyFrame:SetSize(width, height)
    copyFrame:SetPoint("CENTER")
    copyFrame:SetFrameStrata("DIALOG")
    copyFrame:SetToplevel(true)
    copyFrame:SetMovable(true)
    copyFrame:EnableMouse(true)
    copyFrame:RegisterForDrag("LeftButton")
    copyFrame:SetScript("OnDragStart", copyFrame.StartMoving)
    copyFrame:SetScript("OnDragStop", copyFrame.StopMovingOrSizing)
    copyFrame:SetClampedToScreen(true)
    if copyFrame.SetTitle then copyFrame:SetTitle(L.COPY_TITLE) end
    tinsert(UISpecialFrames, "ChatArchiveCopyFrame")

    local hint = copyFrame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", 18, -32)
    hint:SetPoint("RIGHT", -18, 0)
    hint:SetJustifyH("LEFT")
    copyFrame.Hint = hint

    local scroll = CreateFrame("ScrollFrame", nil, copyFrame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 16, -52)
    scroll:SetPoint("BOTTOMRIGHT", -34, 16)
    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetFontObject(ChatFontNormal)
    edit:SetWidth(width - 60)
    edit:SetScript("OnEscapePressed", function() copyFrame:Hide() end)
    -- Read-only: the text opens selected, so a key pressed would replace it.
    edit:SetScript("OnTextChanged", function(self, userInput)
        if userInput and copyFrame.text then self:SetText(copyFrame.text) self:HighlightText() end
    end)
    scroll:SetScrollChild(edit)
    copyFrame.Edit = edit
    UI.Skin(copyFrame)
end

-- The results' lines in the copy box, selected: all of them, or the COPY_LINES around the one in view.
local function OpenCopy()
    local n = #shownRows
    if n == 0 then return end
    local first, last = 1, n
    if n > COPY_LINES then
        first = math.max(1, math.min(n - COPY_LINES + 1, MiddleIndex() - math.floor(COPY_LINES / 2)))
        last = first + COPY_LINES - 1
    end
    local lines = {}
    for k = first, last do lines[#lines + 1] = PlainText((Query.Format(shownRows[k], currentFilter))) end
    if not copyFrame then BuildCopy() end
    local key = IsMacClient and IsMacClient() and "Cmd+C" or "Ctrl+C"
    copyFrame.Hint:SetText(n > COPY_LINES and L.COPY_HINT_PART:format(#lines, n, key) or L.COPY_HINT:format(#lines, key))
    UI.ChatFont(copyFrame.Edit)
    copyFrame.text = table.concat(lines, "\n")
    copyFrame.Edit:SetText(copyFrame.text)
    copyFrame:Show()
    copyFrame.Edit:SetFocus()
    copyFrame.Edit:HighlightText()
end

-- The first line at or after the row, in the middle of the results.
local function CenterOn(row)
    local box, n, at = frame.Results, #shownRows, #shownRows
    for k, shown in ipairs(shownRows) do
        if shown >= row then at = k break end
    end
    box:SetScrollOffset(math.max(0, n - at - math.floor(box:GetNumVisibleLines() / 2)))
end

local function Show(results, filter)
    local box = frame.Results
    box:Clear()
    wipe(shownRows)
    local first = math.max(1, #results - MAX_SHOWN + 1)
    for k = first, #results do
        box:AddMessage(Query.Format(results[k], filter))
        shownRows[#shownRows + 1] = results[k]
    end
    if anchorRow then CenterOn(anchorRow) else box:ScrollToBottom() end
    anchorRow = nil
    frame.Copy:SetEnabled(#shownRows > 0)
    if #results == 0 then
        frame.Status:SetText(L.NO_RESULTS)
    elseif #results > MAX_SHOWN then
        frame.Status:SetText(L.RESULTS_CAPPED:format(#results, MAX_SHOWN))
    else
        frame.Status:SetText(L.RESULTS:format(#results))
    end
end

function UI.Refresh()
    if not frame or not frame:IsShown() then return end
    local filter, err = Query.Build(ReadFields())
    if not filter then
        currentFilter = nil
        frame.Status:SetText("|cffff4040" .. err .. "|r")
        return
    end
    -- A search cleared (its words or sender gone): the line looked at stays in view, amid all around it.
    local searched = currentFilter and (#currentFilter.words > 0 or currentFilter.sender ~= "")
    anchorRow = searched and #filter.words == 0 and filter.sender == "" and MiddleRow() or nil
    currentFilter = filter
    Query.RefreshFriends()
    Query.RunAsync(filter, function(results) Show(results, filter) end)
end

local refreshTimer
local function RefreshSoon()
    if refreshTimer then refreshTimer:Cancel() end
    refreshTimer = C_Timer.NewTimer(0.35, UI.Refresh)
end

local function BuildSettings(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetPoint("TOPLEFT", parent, "TOPLEFT", 14, -30)
    panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -14, 8)
    panel:Hide()

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    title:SetPoint("TOPLEFT")
    title:SetText(L.RECORD)

    local settings = Store.Settings()
    local COLUMN, PER_ROW = 150, 3
    local y = -18
    for i, cat in ipairs(Store.CATEGORIES) do
        local check = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
        check:SetPoint("TOPLEFT", ((i - 1) % PER_ROW) * COLUMN, y - math.floor((i - 1) / PER_ROW) * 24)
        check:SetSize(24, 24)
        local label = check.Text or check:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        label:SetPoint("LEFT", check, "RIGHT", 2, 0)
        label:SetText(Query.CategoryLabel(cat))
        check:SetChecked(settings.record[cat])
        check:SetScript("OnClick", function(self) settings.record[cat] = self:GetChecked() and true or false end)
    end
    y = y - math.ceil(#Store.CATEGORIES / PER_ROW) * 24 - 6

    local customTitle = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    customTitle:SetPoint("TOPLEFT", 0, y)
    customTitle:SetPoint("RIGHT")
    customTitle:SetJustifyH("LEFT")
    customTitle:SetText(L.RECORD_CUSTOM)
    panel.channelChecks = {}
    panel.channelTop = y - 18

    local function Number(labelText, key, yOffset)
        local label = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        label:SetPoint("BOTTOMLEFT", 0, yOffset)
        label:SetText(labelText)
        local box = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
        box:SetSize(70, 20)
        box:SetAutoFocus(false)
        box:SetNumeric(true)
        box:SetPoint("LEFT", label, "RIGHT", 10, 0)
        box:SetScript("OnShow", function(self) self:SetText(tostring(settings[key])) end)
        box:SetScript("OnEnterPressed", function(self)
            local v = tonumber(self:GetText())
            if v and (key ~= "maxRows" or v > 0) then settings[key] = v; Store.Prune() end
            self:SetText(tostring(settings[key]))
            self:ClearFocus()
        end)
        box:HookScript("OnEditFocusLost", function(self) self:SetText(tostring(settings[key])) end)
        return box
    end
    Number(L.KEEP_ROWS, "maxRows", 52)
    Number(L.KEEP_DAYS, "maxDays", 30)

    local stored = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    stored:SetPoint("BOTTOMLEFT", 0, 14)
    panel.Stored = stored

    local note = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    note:SetPoint("BOTTOMLEFT", 0, 0)
    note:SetPoint("RIGHT")
    note:SetJustifyH("LEFT")
    note:SetText(L.SAVE_NOTE)

    local clear = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    clear:SetHeight(20)
    clear:SetPoint("BOTTOMRIGHT", 0, 22)
    clear:SetText(L.CLEAR)
    clear:SetWidth(math.max(120, clear:GetTextWidth() + 24))
    clear:SetScript("OnClick", function() StaticPopup_Show("CHATARCHIVE_CLEAR") end)

    panel:SetScript("OnShow", function(self)
        self.Stored:SetText(L.STORED:format(Store.ServerCount(), Store.Count()))
        for _, c in ipairs(self.channelChecks) do c:Hide() end
        local made = false
        for i, name in ipairs(SortedChannels()) do
            local check = self.channelChecks[i]
            if not check then
                made = true
                check = CreateFrame("CheckButton", nil, self, "UICheckButtonTemplate")
                check:SetSize(24, 24)
                check.label = check.Text or check:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
                check.label:SetPoint("LEFT", check, "RIGHT", 2, 0)
                check:SetScript("OnClick", function(b) settings.skipChannels[b.channel] = (not b:GetChecked()) or nil end)
                self.channelChecks[i] = check
            end
            check:SetPoint("TOPLEFT", ((i - 1) % PER_ROW) * COLUMN, self.channelTop - math.floor((i - 1) / PER_ROW) * 24)
            check.channel = name
            check.label:SetText(name)
            check:SetChecked(not settings.skipChannels[name])
            check:Show()
        end
        if made then UI.Skin(parent) end
    end)
    return panel
end

local SUGGESTIONS = 8
local UNLIST_LINK = "addon:ChatArchive:unlist:"
local EDIT_LINK = "addon:ChatArchive:edit:"

local function Trim(text) return (text or ""):gsub("%s+", " "):match("^%s*(.-)%s*$") end

-- The lists page, one tab per list (blacklist, good deeds): add anyone by typing a name (offered from
-- the archive, friends and the group), and the list itself, newest first, each with a remove link.
-- The wheel: three lines; with Ctrl, a page; with Shift, the oldest or the newest.
local function OnWheel(self, delta)
    if IsShiftKeyDown() then
        if delta > 0 then self:ScrollToTop() else self:ScrollToBottom() end
    elseif IsControlKeyDown() then
        if delta > 0 then self:PageUp() else self:PageDown() end
    else
        for _ = 1, 3 do
            if delta > 0 then self:ScrollUp() else self:ScrollDown() end
        end
    end
end

-- A thin scroll bar beside a message list, as the chat frame has (MinimalScrollBar); the wheel stays OnWheel.
local function AddScrollBar(list)
    if not (ScrollUtil and ScrollUtil.InitScrollingMessageFrameWithScrollBar) then return nil end
    local ok, bar = pcall(CreateFrame, "EventFrame", nil, list:GetParent(), "MinimalScrollBar")
    if not ok or not bar then return nil end
    bar:SetPoint("TOPLEFT", list, "TOPRIGHT", 4, 0)
    bar:SetPoint("BOTTOMLEFT", list, "BOTTOMRIGHT", 4, 0)
    ScrollUtil.InitScrollingMessageFrameWithScrollBar(list, bar, true)
    return bar
end

local function BuildBlacklist(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetPoint("TOPLEFT", parent, "TOPLEFT", 14, -28)
    panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -14, 8)
    panel:Hide()

    local function PlainBox(width, hint)
        local box = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
        box:SetSize(width, 22)
        box:SetAutoFocus(false)
        SetBoxHint(box, hint)
        box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        return box
    end

    local KIND_TEXT = {
        black = { tab = L.TAB_BLACK, hint = L.BLACKLIST_REASON_HINT, add = L.BLACKLIST_ADD_BUTTON, note = L.BLACKLIST_BY_NAME, count = L.BLACKLIST_COUNT },
        good = { tab = L.TAB_GOOD, hint = L.GOOD_TEXT_HINT, add = L.GOOD_ADD_BUTTON, note = L.GOOD_BY_NAME, count = L.GOOD_COUNT },
        note = { tab = L.TAB_NOTE, hint = L.NOTE_TEXT_HINT, add = L.GOOD_ADD_BUTTON, note = L.NOTE_BY_NAME, count = L.NOTE_COUNT },
    }
    panel.kind = "good"
    panel.Tabs = {}
    local previous
    for _, kind in ipairs({ "good", "note", "black" }) do
        local tab = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        tab:SetSize(70, 20)
        if previous then tab:SetPoint("LEFT", previous, "RIGHT", 4, 0) else tab:SetPoint("TOPLEFT", 0, 0) end
        tab:SetText(KIND_TEXT[kind].tab)
        tab:SetScript("OnClick", function() panel:SetKind(kind) end)
        panel.Tabs[kind] = tab
        previous = tab
    end
    -- The page shown: a bar under its tab, as tabs mark theirs (a disabled button read as the one not chosen).
    local gold = NORMAL_FONT_COLOR
    panel.TabBar = panel:CreateTexture(nil, "OVERLAY")
    panel.TabBar:SetHeight(2)
    panel.TabBar:SetColorTexture(gold and gold.r or 1, gold and gold.g or 0.82, gold and gold.b or 0)

    local add = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    add:SetSize(60, 20)
    add:SetPoint("TOPRIGHT", 0, -24)
    panel.Add = add

    local share = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    share:SetSize(60, 20)
    share:SetPoint("TOPRIGHT", 0, 0)
    share:SetText(L.SHARE_BUTTON)
    share:SetScript("OnClick", function() ns.Share.Open() end)
    panel.Share = share

    local name = PlainBox(150, L.BLACKLIST_NAME_HINT)
    name:SetPoint("TOPLEFT", 4, -24)
    panel.Name = name
    local reason = PlainBox(150, L.BLACKLIST_REASON_HINT)
    reason:SetPoint("LEFT", name, "RIGHT", 12, 0)
    reason:SetPoint("RIGHT", add, "LEFT", -10, 0)
    panel.Reason = reason

    local note = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    note:SetPoint("TOPLEFT", 0, -50)
    note:SetPoint("RIGHT")
    note:SetJustifyH("LEFT")
    panel.Note = note

    local list = CreateFrame("ScrollingMessageFrame", nil, panel)
    list:SetPoint("TOPLEFT", 0, -80)
    list:SetPoint("BOTTOMRIGHT", -14, 18)
    list:SetFontObject(ChatFontNormal)
    list:SetJustifyH("LEFT")
    list:SetFading(false)
    list:SetMaxLines(1000)
    list:SetHyperlinksEnabled(true)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", OnWheel)
    AddScrollBar(list)
    list:SetScript("OnHyperlinkClick", function(self, link, text, button)
        local action, kind, listed = link:match("^addon:ChatArchive:(%a+):(%a+):(.+)$")
        if action == "unlist" then
            ns.Social.Remove(kind, listed)
        elseif action == "edit" then
            local entry = Store.List(kind)[listed]
            if entry then ns.Social.ShowPrompt(kind, listed, entry.guid) end
        else
            OnHyperlinkClick(self, link, text, button)
        end
    end)
    list:SetScript("OnHyperlinkEnter", function(self, link)
        if link:match("^player:") then ns.Social.ShowLinkTooltip(self, link) end
    end)
    list:SetScript("OnHyperlinkLeave", function() ns.Social.HideLinkTooltip() end)
    panel.List = list

    local status = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    status:SetPoint("BOTTOMLEFT", 0, 0)
    panel.Status = status

    local suggestions = {}
    local function HideSuggestions() for _, b in ipairs(suggestions) do b:Hide() end end
    for i = 1, SUGGESTIONS do
        local b = CreateFrame("Button", nil, panel)
        b:SetSize(170, 16)
        b:SetPoint("TOPLEFT", name, "BOTTOMLEFT", -6, -2 - (i - 1) * 16)
        b:SetFrameLevel((panel:GetFrameLevel() or 0) + 10)
        local bg = b:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0, 0, 0, 0.92)
        b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        b.label = b:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        b.label:SetPoint("LEFT", 6, 0)
        b:SetScript("OnClick", function(self)
            name:SetText(self.value)
            HideSuggestions()
            reason:SetFocus()
        end)
        b:Hide()
        suggestions[i] = b
    end
    panel.Suggestions = suggestions

    name:HookScript("OnTextChanged", function(self, userInput)
        if not userInput then return end
        HideSuggestions()
        local typed = Trim(self:GetText()):lower()
        if typed == "" then return end
        local shown = 0
        for _, known in ipairs(panel.known or {}) do
            if known:lower():find(typed, 1, true) and known ~= Trim(self:GetText()) then
                shown = shown + 1
                local b = suggestions[shown]
                b.value = known
                b.label:SetText(known)
                b:Show()
                if shown == SUGGESTIONS then break end
            end
        end
    end)
    name:HookScript("OnEditFocusLost", function() C_Timer.After(0.2, HideSuggestions) end)
    name:SetScript("OnEnterPressed", function() reason:SetFocus() end)

    function panel:Refresh()
        list:Clear()
        local kind = self.kind
        local entries = ns.Social.Entries(kind)
        for _, item in ipairs(entries) do
            local entry = item.entry
            local remove = "|cffff4040|H" .. UNLIST_LINK .. kind .. ":" .. item.name .. "|h[" .. L.UNBLACKLIST_SHORT .. "]|h|r"
                .. "|cff66bbff|H" .. EDIT_LINK .. kind .. ":" .. item.name .. "|h[" .. L.EDIT_SHORT .. "]|h|r"
            local player = ns.Social.PlayerLink(item.name, "[" .. item.name .. "]", entry.guid)
            local described = ns.Social.RaceClassText(entry)
            if described then player = player .. " " .. described end
            -- Every note, newest first, each with the day and the character that wrote it (and changed it);
            -- then when and by whom the player was added, and when the entry last changed.
            local meta, written = { ns.Social.EntryByText(entry, L.DATE) }, {}
            for i = #entry.notes, 1, -1 do
                local n = entry.notes[i]
                written[#written + 1] = "|cff808080" .. L.LIST_NOTE_BY:format(ns.Social.NoteByText(n, L.DAY, true))
                    .. "|r" .. n.text
            end
            local text = table.concat(written, L.NOTES_SEPARATOR)
            if #written == 0 then text = ns.Social.Latest(kind, entry) end
            if not entry.guid then meta[#meta + 1] = L.BLACKLIST_NO_GUID end
            local line = L.LIST_ENTRY:format(remove, player, text)
            if #meta > 0 then line = line .. " |cff808080" .. L.LIST_META:format(table.concat(meta, L.SEPARATOR)) .. "|r" end
            list:AddMessage(line)
        end
        list:ScrollToTop()
        status:SetText(KIND_TEXT[kind].count:format(#entries))
    end

    function panel:SetKind(kind)
        self.kind = kind
        self.TabBar:ClearAllPoints()
        self.TabBar:SetPoint("TOPLEFT", self.Tabs[kind], "BOTTOMLEFT", 4, -1)
        self.TabBar:SetPoint("TOPRIGHT", self.Tabs[kind], "BOTTOMRIGHT", -4, -1)
        reason.hint:SetText(KIND_TEXT[kind].hint)
        add:SetText(KIND_TEXT[kind].add)
        note:SetText(KIND_TEXT[kind].note)
        self:Refresh()
    end

    local function Submit()
        local typed = Trim(name:GetText())
        if typed == "" then
            status:SetText("|cffff4040" .. L.BLACKLIST_NEED_NAME .. "|r")
            return
        end
        ns.Social.Add(panel.kind, typed, nil, reason:GetText())
        name:SetText("")
        reason:SetText("")
        HideSuggestions()
        name:ClearFocus()
        reason:ClearFocus()
    end
    add:SetScript("OnClick", Submit)
    reason:SetScript("OnEnterPressed", Submit)

    panel:SetScript("OnShow", function(self)
        self.known = ns.Social.KnownNames()
        HideSuggestions()
        self:SetKind(self.kind)
    end)
    return panel
end

local MIN_WIDTH, HEIGHT = 500, 330

-- Daylight UI's plugin API (major version 1); nil without it.
local function DaylightAPI()
    local API = type(DaylightUI) == "table" and DaylightUI.API
    if type(API) ~= "table" or API.major ~= 1 then return nil end
    return API
end

-- Daylight UI's chat hides the chat frame's button bar, keeps the game's chat frames at alpha 0 and
-- shows a panel of its own, which its plugin API hands out to dock to; nil without it.
local function DaylightChat()
    local API = DaylightAPI()
    if not API or not API.GetFrame then return nil end
    local ok, panel = pcall(API.GetFrame, "chat")
    return ok and panel or nil
end

-- The message list of Daylight UI's own chat box (its "Daylight" chat style), which draws the chat in
-- its own font and size; nil in its Classic style, where the game's chat frames show.
local function DaylightChatLines()
    local API = DaylightAPI()
    if not API or not API.ChatLines then return nil end
    local ok, lines = pcall(API.ChatLines, "main")
    return ok and lines or nil
end

-- Daylight UI's skin engine calls a plugin's skin once, with its kit; windows made later are dressed
-- with the kept kit.
local daylightKit, skinAsked, skinWaiting, skinned = nil, false, {}, {}
local chatLooked = {}   -- windows docked to the chat, which wear the chat panel's look

-- Daylight UI's chat panel can have a border, corners and background of its own, unlike the windows
-- Kit.Window dresses: a window docked to it takes the panel's shell settings, its colours of the moment
-- (a hover's accent) left out. Only on a window the kit dressed, whose game art is gone.
local SHELL_COLORS = { borderColor = true, bandColor = true, borderPair = true }
local function ChatLook(window)
    local Style = type(DaylightUI) == "table" and DaylightUI.Style
    local chat = DaylightChat()
    if not (daylightKit and skinned[window] and chat and type(Style) == "table" and Style.GetShell and Style.Shell) then return end
    local ok, shell = pcall(Style.GetShell, chat)
    if not ok or type(shell) ~= "table" or type(shell.opts) ~= "table" then return end
    local opts = { quiet = true }
    for k, v in pairs(shell.opts) do
        if not SHELL_COLORS[k] then opts[k] = v end
    end
    pcall(Style.Shell, window, opts)
end

local function Dress(window)
    pcall(daylightKit.Window, window)
    pcall(daylightKit.Auto, window)
    if chatLooked[window] then ChatLook(window) end
end

-- Gives a ChatArchive window Daylight UI's window look; nothing without Daylight UI. Called again
-- after the window makes new controls, it dresses those: Kit.Auto skips what it has dressed.
function UI.Skin(window)
    if daylightKit then
        if skinned[window] then pcall(daylightKit.Auto, window) else Dress(window) end
        skinned[window] = true
        return
    end
    if skinned[window] then return end
    local API = DaylightAPI()
    if not API or not API.For then return end
    skinned[window] = true
    skinWaiting[#skinWaiting + 1] = window
    if skinAsked then return end
    skinAsked = true
    local ok, me = pcall(API.For, "ChatArchive")
    if not ok or type(me) ~= "table" or not me.RegisterSkin then return end
    pcall(me.RegisterSkin, "ChatArchive", function(Kit)
        daylightKit = Kit
        for _, each in ipairs(skinWaiting) do Dress(each) end
        skinWaiting = {}
    end)
end

-- With Daylight UI's chat, lines in the font, size, outline, shadow and spacing of the chat as it shows:
-- its chat box's, else the game's chat frames' (its Classic style); called on every open. A
-- ScrollingMessageFrame redraws every line on SetFont, so only a change is set.
function UI.ChatFont(...)
    if not DaylightChat() then return end
    local chat = DaylightChatLines() or DEFAULT_CHAT_FRAME
    if not chat or not chat.GetFont then return end
    local file, size, flags = chat:GetFont()
    if type(file) ~= "string" or type(size) ~= "number" then return end
    flags = flags or ""
    local sx, sy, sr, sg, sb, sa, spacing
    if chat.GetShadowOffset then sx, sy = chat:GetShadowOffset() end
    if chat.GetShadowColor then sr, sg, sb, sa = chat:GetShadowColor() end
    if chat.GetSpacing then spacing = chat:GetSpacing() end
    for i = 1, select("#", ...) do
        local lines = select(i, ...)
        local f, s, fl = lines:GetFont()
        if f ~= file or s ~= size or (fl or "") ~= flags then lines:SetFont(file, size, flags) end
        if type(sx) == "number" and type(sy) == "number" then lines:SetShadowOffset(sx, sy) end
        if type(sr) == "number" then lines:SetShadowColor(sr, sg, sb, sa or 1) end
        if type(spacing) == "number" and lines:GetSpacing() ~= spacing then lines:SetSpacing(spacing) end
    end
end

local DAYLIGHT_BUTTON = 20

-- Sits on top of the default chat frame's tabs (or above Daylight UI's chat panel and the button on its
-- corner), as wide; re-docked on every open.
local function Dock()
    local chat = DEFAULT_CHAT_FRAME
    frame:ClearAllPoints()
    local daylight = DaylightChat()
    if daylight then
        frame:SetSize(math.max(MIN_WIDTH, daylight:GetWidth() or 0), HEIGHT)
        frame:SetPoint("BOTTOMLEFT", daylight, "TOPLEFT", 0, DAYLIGHT_BUTTON + 6)
        return
    end
    if not chat then
        frame:SetSize(MIN_WIDTH, HEIGHT)
        frame:SetPoint("CENTER")
        return
    end
    local width = (chat.GetWidth and chat:GetWidth()) or 0
    frame:SetSize(math.max(MIN_WIDTH, width + 12), HEIGHT)
    frame:SetPoint("BOTTOMLEFT", chat, "TOPLEFT", -6, 30)
end

local function Build()
    frame = CreateFrame("Frame", "ChatArchiveFrame", UIParent, "ButtonFrameTemplate")
    if ButtonFrameTemplate_HidePortrait then ButtonFrameTemplate_HidePortrait(frame) end
    frame:SetSize(MIN_WIDTH, HEIGHT)
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:SetClampedToScreen(true)
    if frame.SetTitle then frame:SetTitle(L.TITLE) end
    if frame.Inset then
        frame.Inset:ClearAllPoints()
        frame.Inset:SetPoint("TOPLEFT", 4, -80)
        frame.Inset:SetPoint("BOTTOMRIGHT", -6, 22)
    end
    tinsert(UISpecialFrames, "ChatArchiveFrame")

    -- Along the bottom bar right of the status line, as the game's windows of this kind have theirs: up in
    -- the title bar they sat on its edge, and under its art in the default UI. Reset and Copy go last, leaving
    -- no gap on the pages without them.
    local function Fit(button) button:SetWidth(math.max(56, button:GetTextWidth() + 20)) end
    local settingsButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    settingsButton:SetHeight(18)
    settingsButton:SetPoint("BOTTOMRIGHT", -8, 3)
    settingsButton:SetText(L.SETTINGS)
    Fit(settingsButton)
    frame.SettingsButton = settingsButton

    local blacklistButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    blacklistButton:SetHeight(18)
    blacklistButton:SetPoint("RIGHT", settingsButton, "LEFT", -4, 0)
    blacklistButton:SetText(L.LISTS_BUTTON)
    Fit(blacklistButton)
    frame.BlacklistButton = blacklistButton

    local reset = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    reset:SetHeight(18)
    reset:SetPoint("RIGHT", blacklistButton, "LEFT", -4, 0)
    reset:SetText(L.RESET)
    Fit(reset)
    reset:SetScript("OnClick", function() UI.SetFields({}) end)
    frame.Reset = reset

    local copy = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    copy:SetHeight(18)
    copy:SetPoint("RIGHT", reset, "LEFT", -4, 0)
    copy:SetText(L.COPY)
    Fit(copy)
    copy:SetScript("OnClick", OpenCopy)
    frame.Copy = copy

    frame.Sender = NewBox(frame, 110, L.SENDER_HINT)
    frame.Sender:SetPoint("TOPRIGHT", -12, -28)
    frame.Text = NewBox(frame, 200, L.SEARCH_HINT)
    frame.Text:SetPoint("TOPLEFT", 16, -28)
    frame.Text:SetPoint("RIGHT", frame.Sender, "LEFT", -12, 0)
    frame.From = NewBox(frame, 92, L.FROM_HINT)
    frame.From:SetPoint("TOPLEFT", 16, -54)
    frame.To = NewBox(frame, 92, L.TO_HINT)
    frame.To:SetPoint("LEFT", frame.From, "RIGHT", 10, 0)
    for _, box in ipairs({ frame.Text, frame.Sender, frame.From, frame.To }) do
        box:HookScript("OnTextChanged", function(_, userInput) if userInput then RefreshSoon() end end)
    end

    -- The character menu keeps to the right edge, under the sender box (the rows are 26 apart); the channel
    -- filter fills the room left of it instead of growing with its text, which cuts off a long channel name.
    frame.Characters = CreateFrame("DropdownButton", nil, frame, "WowStyle1DropdownTemplate")
    frame.Characters:SetPoint("RIGHT", frame.Sender, "RIGHT", 0, -26)
    frame.Characters:SetWidth(130)

    frame.Channels = CreateFrame("DropdownButton", nil, frame, "WowStyle1FilterDropdownTemplate")
    frame.Channels:SetPoint("LEFT", frame.To, "RIGHT", 10, 0)
    frame.Channels:SetPoint("RIGHT", frame.Characters, "LEFT", -8, 0)
    frame.Channels.resizeToText = false
    local label = frame.Channels.Text
    if type(label) == "table" and label.SetPoint then
        label:ClearAllPoints()
        label:SetPoint("LEFT", 10, 0)
        label:SetPoint("RIGHT", -22, 0)
        label:SetJustifyH("CENTER")
    end
    frame.Channels:SetupMenu(ChannelMenu)

    selectedCharacter = Store.PlayerName()
    frame.Characters:SetupMenu(CharacterMenu)

    local results = CreateFrame("ScrollingMessageFrame", nil, frame)
    results:SetPoint("TOPLEFT", 12, -84)
    results:SetPoint("BOTTOMRIGHT", -26, 26)
    results:SetFontObject(ChatFontNormal)
    results:SetJustifyH("LEFT")
    results:SetFading(false)
    results:SetMaxLines(MAX_SHOWN)
    results:SetHyperlinksEnabled(true)
    results:EnableMouseWheel(true)
    results:SetScript("OnMouseWheel", OnWheel)
    frame.ResultsBar = AddScrollBar(results)
    results:SetScript("OnHyperlinkClick", OnHyperlinkClick)
    results:SetScript("OnHyperlinkEnter", OnHyperlinkEnter)
    results:SetScript("OnHyperlinkLeave", function()
        ns.Social.HideLinkTooltip()
        GameTooltip:Hide()
    end)
    frame.Results = results

    frame.Status = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    frame.Status:SetPoint("BOTTOMLEFT", 14, 7)

    frame.Settings = BuildSettings(frame)
    frame.Blacklist = BuildBlacklist(frame)
    local searchWidgets = { frame.Text, frame.Sender, frame.From, frame.To, frame.Channels, frame.Characters, results, reset, copy, frame.Status }
    if frame.ResultsBar then searchWidgets[#searchWidgets + 1] = frame.ResultsBar end
    frame.mode = "search"
    -- One page at a time: the search, the settings or the blacklist.
    function frame:SetMode(mode)
        self.mode = mode
        for _, w in ipairs(searchWidgets) do w:SetShown(mode == "search") end
        self.Settings:SetShown(mode == "settings")
        self.Blacklist:SetShown(mode == "blacklist")
        settingsButton:SetText(mode == "settings" and L.BACK or L.SETTINGS)
        blacklistButton:SetText(mode == "blacklist" and L.BACK or L.LISTS_BUTTON)
        Fit(settingsButton)
        Fit(blacklistButton)
        if mode == "search" then UI.Refresh() end
    end
    settingsButton:SetScript("OnClick", function() frame:SetMode(frame.mode == "settings" and "search" or "settings") end)
    blacklistButton:SetScript("OnClick", function() frame:SetMode(frame.mode == "blacklist" and "search" or "blacklist") end)

    frame:SetScript("OnShow", function()
        Dock()
        ChatLook(frame)
        UI.ChatFont(results, frame.Blacklist.List)
        UI.Refresh()
    end)
    UpdateChannelText()
    frame:Hide()
    chatLooked[frame] = true
    UI.Skin(frame)
end

-- Fills the search fields (slash command, tests) and runs the search.
function UI.SetFields(fields)
    if not frame then Build() end
    frame.Text:SetText(fields.text or "")
    frame.Sender:SetText(fields.sender or "")
    frame.From:SetText(fields.from or "")
    frame.To:SetText(fields.to or "")
    wipe(selectedChannels)
    for k in pairs(fields.channels or {}) do selectedChannels[k] = true end
    UpdateChannelText()
    selectedCharacter = fields.character or Store.PlayerName()
    if frame.Characters.GenerateMenu then frame.Characters:GenerateMenu() end
    if frame:IsShown() then UI.Refresh() else frame:Show() end
end

-- Opens the window on one list's page ("black", "good", "note").
function UI.OpenList(kind)
    if not frame then Build() end
    frame:Show()
    frame:SetMode("blacklist")
    frame.Blacklist:SetKind(kind)
end

function UI.Toggle()
    if not frame then Build() end
    frame:SetShown(not frame:IsShown())
end

Store.onReset = function()
    if frame and frame:IsShown() then
        UI.Refresh()
    else
        Query.Cancel()
    end
end

-- A running search picks new rows up itself; appending here too would show them twice.
Store.OnAppend(function(row, pruned)
    -- Pruning renumbers the rows: the lines shown no longer know theirs.
    if pruned then wipe(shownRows) end
    if pruned or not frame or not frame:IsShown() or not currentFilter or row[2] == "GAP" or Query.IsRunning() then return end
    local i = Store.Count()
    if Store.Rows()[i] == row and Query.Matches(currentFilter, i) then
        frame.Results:AddMessage(Query.Format(i, currentFilter))
        shownRows[#shownRows + 1] = i
        frame.Copy:SetEnabled(true)
    end
end)

ns.Social.onChange = function()
    ns.Share.OnListsChanged()
    ns.Plates.Refresh()
    if not frame or not frame:IsShown() then return end
    if frame.mode == "blacklist" then
        frame.Blacklist:Refresh()
    elseif frame.mode == "search" then
        UI.Refresh()
    end
end

StaticPopupDialogs["CHATARCHIVE_FORGET"] = {
    text = L.FORGET_CONFIRM,
    button1 = L.YES,
    button2 = L.NO,
    OnAccept = function(_, name)
        if name == Store.PlayerName() then return end
        -- Switched first: deleting refreshes the open search.
        if selectedCharacter == name then selectedCharacter = Store.PlayerName() end
        Store.ForgetCharacter(name)
        if frame and frame.Characters.GenerateMenu then frame.Characters:GenerateMenu() end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

StaticPopupDialogs["CHATARCHIVE_CLEAR"] = {
    text = L.CLEAR_CONFIRM,
    button1 = L.YES,
    button2 = L.NO,
    OnAccept = function()
        Store.Clear()
        if frame and frame.Settings:IsShown() then
            frame.Settings.Stored:SetText(L.STORED:format(Store.ServerCount(), Store.Count()))
        end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

SLASH_CHATARCHIVE1 = "/cha"
SLASH_CHATARCHIVE2 = "/chatarchive"
SlashCmdList.CHATARCHIVE = function(msg)
    msg = msg and msg:match("^%s*(.-)%s*$") or ""
    if msg == "help" or msg == "?" then
        print(L.SLASH_HELP)
    elseif msg == "share" then
        ns.Share.Open()
    elseif msg == "black" or msg == "blacklist" or msg == "good" or msg == "note" then
        UI.OpenList((msg == "good" or msg == "note") and msg or "black")
    elseif msg == "" then
        UI.Toggle()
    else
        UI.SetFields(Query.ParseCommand(msg))
    end
end

function ChatArchive_OnAddonCompartmentClick()
    UI.Toggle()
end

-- A button on the default chat frame's button bar, above the chat menu button; it fades with the bar.
local function CreateChatButton()
    local bar = _G.ChatFrame1ButtonFrame or (DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.buttonFrame)
    if not bar or _G.ChatArchiveChatButton then return end
    local button = CreateFrame("Button", "ChatArchiveChatButton", bar)
    button:SetSize(32, 32)
    button:SetFrameStrata("MEDIUM")
    if bar.GetLayoutChildren then
        -- Classic clients stack the bar's buttons in a layout; this one sits on top, outside it, so
        -- Blizzard's layout code never handles addon state. Hovering it there does not fade the bar in,
        -- so it follows the bar's fade itself and shows fully under the mouse.
        button:SetPoint("BOTTOM", bar, "TOP", 0, 2)
        if button.SetIgnoreParentAlpha then
            button:SetIgnoreParentAlpha(true)
            button:SetScript("OnUpdate", function(self) self:SetAlpha(self:IsMouseOver() and 1 or bar:GetAlpha()) end)
        end
    elseif _G.ChatFrameMenuButton then
        button:SetPoint("BOTTOM", _G.ChatFrameMenuButton, "TOP", 0, 2)
    else
        button:SetPoint("BOTTOM", bar, "BOTTOM", 0, 34)
    end
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetAtlas("common-search-magnifyingglass")
    icon:SetSize(16, 16)
    icon:SetPoint("CENTER")
    button:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:SetScript("OnClick", function(self, mouseButton)
        if mouseButton == "RightButton" and MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(self, function(_, root)
                root:CreateButton(L.TAB_GOOD, function() UI.OpenList("good") end)
                root:CreateButton(L.TAB_NOTE, function() UI.OpenList("note") end)
                root:CreateButton(L.TAB_BLACK, function() UI.OpenList("black") end)
            end)
        else
            UI.Toggle()
        end
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L.TITLE)
        GameTooltip:AddLine(L.BUTTON_HINT, 1, 1, 1)
        GameTooltip:AddLine(L.BUTTON_LISTS_HINT, 1, 1, 1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Where the button goes when the chat frame's button bar is not there to hold it: on Daylight UI's chat
-- panel, just outside its top left corner (its tab row and icons fill the top edge, its whisper tiles rise
-- at the top right); else, the bar hidden by another UI, in the chat frame's top right corner.
local function PlaceChatButton()
    local button = _G.ChatArchiveChatButton
    if not button then return end
    local daylight = DaylightChat()
    local parent, point, relPoint, y, size
    if daylight then
        parent, point, relPoint, y, size = daylight, "BOTTOMLEFT", "TOPLEFT", 2, DAYLIGHT_BUTTON
    elseif button:GetParent() and not button:GetParent():IsShown() and DEFAULT_CHAT_FRAME then
        parent, point, relPoint, y, size = DEFAULT_CHAT_FRAME, "TOPRIGHT", "TOPRIGHT", 0, 24
    else
        return
    end
    button:SetParent(parent)
    if button.SetIgnoreParentAlpha then button:SetIgnoreParentAlpha(false) end
    button:SetScript("OnUpdate", nil)
    button:SetAlpha(1)
    button:SetSize(size, size)
    button:ClearAllPoints()
    button:SetPoint(point, parent, relPoint, 0, y)
    button:Show()
end

local loginFrame = CreateFrame("Frame")
loginFrame:RegisterEvent("PLAYER_LOGIN")
loginFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
loginFrame:SetScript("OnEvent", function(_, event, isLogin, isReload)
    if event == "PLAYER_LOGIN" then
        CreateChatButton()
    elseif isLogin or isReload then
        -- Other UIs dress the chat as they load: look once they have.
        C_Timer.After(1, PlaceChatButton)
    end
end)
