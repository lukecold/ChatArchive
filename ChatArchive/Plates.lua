local _, ns = ...
local Store, Social = ns.Store, ns.Social

-- The list marks of a listed player right after the name on their nameplate, as after their name in chat.
local Plates = {}
ns.Plates = Plates

local SIZE = 16
local shown = {}   -- nameplate unit token -> its nameplate, while it is up
local marks = {}   -- nameplate unit token -> the frame holding its marks, while it is on that plate
local spare = {}   -- mark frames on no plate

local function IsSecret(v) return issecretvalue ~= nil and issecretvalue(v) == true end

-- The game reuses its plates, and one carrying a unit addons may not touch makes everything on it
-- forbidden for good. So a mark sits on a plate only while its unit is up, and one turned forbidden is
-- dropped.
local function Forbidden(f)
    local ok, no = pcall(f.IsForbidden, f)
    return not ok or no == true
end

local function TakeMark(plate)
    local mark = table.remove(spare)
    if not mark then
        mark = CreateFrame("Frame")
        mark.icons = {}
    end
    mark:SetParent(plate)
    if Forbidden(mark) then return nil end
    return mark
end

local function ReleaseMark(unit)
    local mark = marks[unit]
    marks[unit] = nil
    if not mark or Forbidden(mark) then return end
    mark:Hide()
    mark:ClearAllPoints()
    mark:SetParent(nil)
    spare[#spare + 1] = mark
end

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

-- The name the plate shows: Daylight UI draws nameplates of its own over the game's; else the game's.
local function NameOf(unit, plate)
    local API = type(DaylightUI) == "table" and DaylightUI.API
    if type(API) == "table" and API.major == 1 and API.GetNameplate and API.GetPart then
        local ok, own = pcall(API.GetNameplate, unit)
        local found, name = false, nil
        if ok and own then found, name = pcall(API.GetPart, own, "name") end
        if found and name then return name end
    end
    return plate.UnitFrame and plate.UnitFrame.name
end

-- Just past the name's last letter, wherever the name sits in its box; beside the health bar when the
-- plate shows no name.
local function Spot(unit, plate)
    local name = NameOf(unit, plate)
    local width = name and name:IsVisible() and name:GetStringWidth()
    if IsSecret(width) or type(width) ~= "number" or width <= 0 then
        local unitFrame = plate.UnitFrame
        return "RIGHT", unitFrame and unitFrame.HealthBarsContainer or plate, "LEFT", -2
    end
    local justify = name:GetJustifyH()
    if justify == "LEFT" then return "LEFT", name, "LEFT", width + 2 end
    if justify == "RIGHT" then return "LEFT", name, "RIGHT", 2 end
    return "LEFT", name, "CENTER", width / 2 + 2
end

local function Place(mark, unit, plate)
    local point, to, toPoint, x = Spot(unit, plate)
    mark:ClearAllPoints()
    mark:SetPoint(point, to, toPoint, x, 0)
end

local function Update(unit, plate)
    local kinds = ListsOf(unit)
    if #kinds == 0 then return ReleaseMark(unit) end
    local mark = marks[unit]
    if mark and (Forbidden(mark) or mark:GetParent() ~= plate) then
        ReleaseMark(unit)
        mark = nil
    end
    if not mark then
        if Forbidden(plate) then return end
        mark = TakeMark(plate)
        if not mark then return end
        marks[unit] = mark
    end
    Place(mark, unit, plate)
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
        -- A frame later: the plate has its name by then, Daylight UI's own plate included.
        if plate then C_Timer.After(0, function() if shown[unit] == plate then Update(unit, plate) end end) end
    else
        shown[unit] = nil
        ReleaseMark(unit)
    end
end)
