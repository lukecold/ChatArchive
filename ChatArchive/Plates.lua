local _, ns = ...
local Store, Social = ns.Store, ns.Social

-- The list marks of a listed player beside the health bar of their nameplate, as beside their name in chat.
local Plates = {}
ns.Plates = Plates

local SIZE = 16
local shown = {}   -- nameplate unit token -> its nameplate, while it is up
local marks = {}   -- nameplate -> the frame holding its marks

local function IsSecret(v) return issecretvalue ~= nil and issecretvalue(v) == true end

-- nil for a nameplate the client keeps from addons (forbidden, as friendly ones are in instances).
local function PlateOf(unit)
    if not C_NamePlate or not C_NamePlate.GetNamePlateForUnit then return nil end
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
    return ok and plate or nil
end

local function ListsOf(unit)
    local ok, isPlayer = pcall(UnitIsPlayer, unit)
    if not ok or IsSecret(isPlayer) or not isPlayer then return {} end
    local guid, name = Store.UnitIdentity(unit)
    if not guid and not name then return {} end
    return Social.ListsOf(name, guid)
end

local function Update(unit, plate)
    local kinds, mark = ListsOf(unit), marks[plate]
    if #kinds == 0 then
        if mark then mark:Hide() end
        return
    end
    if not mark then
        mark = CreateFrame("Frame", nil, plate)
        mark.icons = {}
        marks[plate] = mark
    end
    -- Unit frames are pooled and move between nameplates: anchor to the one this plate holds now.
    local unitFrame = plate.UnitFrame
    local bar = unitFrame and unitFrame.HealthBarsContainer or plate
    mark:ClearAllPoints()
    mark:SetPoint("RIGHT", bar, "LEFT", -2, 0)
    mark:SetSize(#kinds * SIZE, SIZE)
    for i, kind in ipairs(kinds) do
        local icon = mark.icons[i]
        if not icon then
            icon = mark:CreateTexture(nil, "OVERLAY")
            icon:SetSize(SIZE, SIZE)
            mark.icons[i] = icon
        end
        icon:SetTexture(Social.IconFile(kind))
        icon:ClearAllPoints()
        icon:SetPoint("LEFT", mark, "LEFT", (i - 1) * SIZE, 0)
        icon:Show()
    end
    for i = #kinds + 1, #mark.icons do mark.icons[i]:Hide() end
    mark:Show()
end

-- After a list changed.
function Plates.Refresh()
    for unit, plate in pairs(shown) do Update(unit, plate) end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("NAME_PLATE_UNIT_ADDED")
frame:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
frame:SetScript("OnEvent", function(_, event, unit)
    if IsSecret(unit) or type(unit) ~= "string" then return end
    if event == "NAME_PLATE_UNIT_ADDED" then
        local plate = PlateOf(unit)
        shown[unit] = plate
        if plate then Update(unit, plate) end
    else
        local plate = shown[unit]
        shown[unit] = nil
        if plate and marks[plate] then marks[plate]:Hide() end
    end
end)
