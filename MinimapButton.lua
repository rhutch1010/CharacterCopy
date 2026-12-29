local _, ns = ...
local L = ns.L

local MinimapButton = {}
ns.MinimapButton = MinimapButton

local BUTTON_SIZE = 31
local ICON_TEXTURE = "Interface\\Icons\\INV_Misc_Note_01"

local function ComputeMinimapRadius()
    if Minimap and Minimap.GetWidth then
        local w = Minimap:GetWidth()
        if type(w) == "number" and w > 40 then
            return (w / 2) + 8
        end
    end
    return 80
end

function MinimapButton:UpdatePosition()
    if not self.button or not Minimap then
        return
    end
    local angleDeg = (ns.db and type(ns.db.minimapAngle) == "number") and ns.db.minimapAngle or ns.DEFAULTS.minimapAngle
    local rad = math.rad(angleDeg)
    local radius = ComputeMinimapRadius()
    local x = math.cos(rad) * radius
    local y = math.sin(rad) * radius

    self.button:ClearAllPoints()
    self.button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

function MinimapButton:Refresh()
    if not self.button then
        return
    end
    self:UpdatePosition()
    if ns.db and ns.db.minimapShow == false then
        self.button:Hide()
    else
        self.button:Show()
    end
end

local function PopulateTooltip(tooltip)
    tooltip:AddLine(L.MINIMAP_TOOLTIP_TITLE, 1.0, 0.82, 0.0)
    tooltip:AddLine(L.MINIMAP_TOOLTIP_LEFT, 1.0, 1.0, 1.0)
    tooltip:AddLine(L.MINIMAP_TOOLTIP_RIGHT, 1.0, 1.0, 1.0)
    tooltip:AddLine(L.MINIMAP_TOOLTIP_DRAG, 0.8, 0.8, 0.8)
    tooltip:AddLine(L.MINIMAP_TOOLTIP_SLASH, 0.65, 0.85, 0.95)
end

function MinimapButton:Init()
    if self.button or not Minimap then
        return
    end

    local btn = CreateFrame("Button", "GearCopyMinimapButton", Minimap)
    btn:SetSize(BUTTON_SIZE, BUTTON_SIZE)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:SetMovable(true)
    btn:EnableMouse(true)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")

    -- Dark circular backing
    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(20, 20)
    bg:SetPoint("CENTER", btn, "CENTER", 0, 0)
    bg:SetColorTexture(0.05, 0.06, 0.09, 0.9)

    -- Addon icon
    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetSize(18, 18)
    icon:SetPoint("CENTER", btn, "CENTER", 0, 0)
    icon:SetTexture(ICON_TEXTURE)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if btn.CreateMaskTexture then
        local mask = btn:CreateMaskTexture()
        mask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(icon)
        icon:AddMaskTexture(mask)
    end
    btn.Icon = icon

    -- Standard Blizzard circular minimap ring border
    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    btn.Border = border

    -- Standard hover highlight
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")

    -- Subtle pressed offset
    btn:SetScript("OnMouseDown", function()
        icon:SetPoint("CENTER", btn, "CENTER", 1, -1)
    end)
    btn:SetScript("OnMouseUp", function()
        icon:SetPoint("CENTER", btn, "CENTER", 0, 0)
    end)

    -- Dragging around the minimap ring
    btn:SetScript("OnDragStart", function(selfBtn)
        selfBtn.isDragging = true
        selfBtn:LockHighlight()
        GameTooltip:Hide()
        selfBtn:SetScript("OnUpdate", function()
            local cx, cy = Minimap:GetCenter()
            if not (cx and cy) then
                return
            end
            local scale = Minimap:GetEffectiveScale() or 1
            local mx, my = GetCursorPosition()
            mx = mx / scale
            my = my / scale
            local deg = math.deg(math.atan2(my - cy, mx - cx))
            if deg < 0 then
                deg = deg + 360
            end
            if ns.db then
                ns.db.minimapAngle = deg
            end
            self:UpdatePosition()
        end)
    end)

    btn:SetScript("OnDragStop", function(selfBtn)
        selfBtn.isDragging = false
        selfBtn:UnlockHighlight()
        selfBtn:SetScript("OnUpdate", nil)
        icon:SetPoint("CENTER", btn, "CENTER", 0, 0)
    end)

    btn:SetScript("OnClick", function(selfBtn, mouseButton)
        if selfBtn.isDragging then
            return
        end
        if mouseButton == "RightButton" then
            ns.OpenOptions()
        else
            ns.OpenExportWindow()
        end
    end)

    btn:SetScript("OnEnter", function(selfBtn)
        if selfBtn.isDragging then
            return
        end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_LEFT")
        PopulateTooltip(GameTooltip)
        GameTooltip:Show()
    end)

    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    self.button = btn
    self:Refresh()
end

--------------------------------------------------------------------------------
-- Forever Minimap Addon Compartment global hooks (Blizzard_Minimap)
-- TOC AddonCompartmentFunc resolves `_G[funcName](addonName, buttonName)`.
--------------------------------------------------------------------------------
function GearCopy_OnAddonCompartmentClick(_, buttonName)
    if buttonName == "RightButton" then
        ns.OpenOptions()
    else
        ns.OpenExportWindow()
    end
end

function GearCopy_OnAddonCompartmentEnter(_, menuButtonFrame)
    if not GameTooltip then
        return
    end
    GameTooltip:SetOwner(menuButtonFrame or Minimap or UIParent, "ANCHOR_LEFT")
    PopulateTooltip(GameTooltip)
    GameTooltip:Show()
end

function GearCopy_OnAddonCompartmentLeave()
    if GameTooltip then
        GameTooltip:Hide()
    end
end
