local _, ns = ...
local L = ns.L

local CopyFrame = {}
ns.CopyFrame = CopyFrame

local FRAME_WIDTH = 660
local FRAME_HEIGHT = 540
local SCROLL_STEP = 44

local function HasTemplate(name)
    if C_XMLUtil and C_XMLUtil.GetTemplateInfo then
        return C_XMLUtil.GetTemplateInfo(name) ~= nil
    end
    return false
end

local function MarkIgnoredForSmartNav(frame)
    if frame and type(SmartNavigation_MarkFrameIgnored) == "function" and not (InCombatLockdown and InCombatLockdown()) then
        SmartNavigation_MarkFrameIgnored(frame, false)
    end
end

local function MarkFocusableForSmartNav(frame)
    if frame and type(SmartNavigation_MarkFrameFocusable) == "function" and not (InCombatLockdown and InCombatLockdown()) then
        SmartNavigation_MarkFrameFocusable(frame)
    end
end

local function IsGamePadActive()
    if C_GamePad and C_GamePad.IsEnabled and C_GamePad.IsEnabled() then
        if C_InputInterfaceStyle and C_InputInterfaceStyle.GetCurrentStyle then
            local style = C_InputInterfaceStyle.GetCurrentStyle()
            if style ~= nil and style ~= 0 then
                return true
            end
        end
        if C_GamePad.GetActiveDeviceID then
            local id = C_GamePad.GetActiveDeviceID()
            if id and id > 0 then
                return true
            end
        end
    end
    return false
end

local function CreateFocusRing(parent)
    local ring = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    ring:EnableMouse(false)
    ring:SetFrameLevel(parent:GetFrameLevel() + 20)
    if ring.SetBackdrop then
        ring:SetBackdrop({
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 14,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        ring:SetBackdropBorderColor(1.0, 0.82, 0.0, 0.95)
    end
    ring:Hide()
    MarkIgnoredForSmartNav(ring)
    return ring
end

function CopyFrame:UpdateFocusVisual()
    if not self.focusRing then
        return
    end
    local target = self.focusedKey and self.navNodes and self.navNodes[self.focusedKey]
    if self.showFocusVisual and target and target.widget and target.widget:IsVisible() then
        self.focusRing:ClearAllPoints()
        self.focusRing:SetPoint("TOPLEFT", target.widget, "TOPLEFT", -3, 3)
        self.focusRing:SetPoint("BOTTOMRIGHT", target.widget, "BOTTOMRIGHT", 3, -3)
        self.focusRing:Show()
    else
        self.focusRing:Hide()
    end
end

function CopyFrame:SetFocusKey(key, showVisual)
    if not (self.navNodes and self.navNodes[key]) then
        return
    end
    self.focusedKey = key
    if showVisual ~= nil then
        self.showFocusVisual = showVisual
    end
    self:UpdateFocusVisual()
end

function CopyFrame:MoveFocus(direction)
    if not self.navNodes then
        return
    end
    if not self.focusedKey then
        self:SetFocusKey("selectAll", true)
        return
    end

    -- When focused on the text preview, Up/Down scroll the text before leaving
    if self.focusedKey == "preview" and (direction == "up" or direction == "down") then
        local sf = self.scrollFrame
        if sf then
            local curr = sf:GetVerticalScroll() or 0
            local maxScroll = sf:GetVerticalScrollRange() or 0
            if direction == "up" and curr > 1 then
                sf:SetVerticalScroll(math.max(0, curr - SCROLL_STEP))
                return
            elseif direction == "down" and curr < (maxScroll - 1) then
                sf:SetVerticalScroll(math.min(maxScroll, curr + SCROLL_STEP))
                return
            end
        end
    end

    local node = self.navNodes[self.focusedKey]
    local candidate = node and node[direction]
    local seen = {}
    while candidate and not seen[candidate] do
        seen[candidate] = true
        local nextNode = self.navNodes[candidate]
        if nextNode and nextNode.widget and nextNode.widget:IsVisible() and (not nextNode.widget.IsEnabled or nextNode.widget:IsEnabled()) then
            self:SetFocusKey(candidate, true)
            return
        end
        candidate = nextNode and nextNode[direction]
    end
end

function CopyFrame:ActivateFocused()
    local node = self.focusedKey and self.navNodes and self.navNodes[self.focusedKey]
    if not node or not node.onActivate then
        return
    end
    node.onActivate()
end

function CopyFrame:UpdateInputHints()
    if not self.hintText then
        return
    end
    local gamepad = IsGamePadActive()
    if gamepad then
        self.hintText:SetText(L.HINT_GAMEPAD)
    else
        self.hintText:SetText(L.HINT_KEYBOARD)
    end
    self:SyncGamePadCapture()
end

function CopyFrame:SyncGamePadCapture()
    if not self.frame then
        return
    end
    if InCombatLockdown and InCombatLockdown() then
        return
    end
    local shouldCapture = self.frame:IsShown() and IsGamePadActive()
    if self.frame.EnableGamePadButton then
        self.frame:EnableGamePadButton(shouldCapture)
    end
    self.gamepadCapturing = shouldCapture
    if shouldCapture then
        self.showFocusVisual = true
        if not self.focusedKey then
            self.focusedKey = "preview"
        end
        self:UpdateFocusVisual()
    elseif not self.keyboardNavActive then
        self.showFocusVisual = false
        self:UpdateFocusVisual()
    end
end

function CopyFrame:GetControllerDiag()
    local shown = self.frame and self.frame:IsShown() and "shown" or "hidden"
    local capturing = self.gamepadCapturing and "true" or "false"
    local focus = tostring(self.focusedKey or "none")
    local count = tostring(self.padPressCount or 0)
    return string.format("window=%s, capture=%s, focus=%s, padEvents=%s", shown, capturing, focus, count)
end

function CopyFrame:UpdateToggleButtons()
    local activeScope = self.currentScope or "full"
    local scopeButtons = {
        full = self.scopeFullBtn,
        gear = self.scopeGearBtn,
    }
    for scope, btn in pairs(scopeButtons) do
        if btn and btn.ActiveBg then
            if scope == activeScope then
                btn.ActiveBg:Show()
            else
                btn.ActiveBg:Hide()
            end
        end
    end

    local activeFmt = self.currentFormat or "markdown"
    local fmtButtons = {
        markdown = self.fmtMarkdownBtn,
        compact = self.fmtCompactBtn,
        json = self.fmtJsonBtn,
    }
    for fmt, btn in pairs(fmtButtons) do
        if btn and btn.ActiveBg then
            if fmt == activeFmt then
                btn.ActiveBg:Show()
            else
                btn.ActiveBg:Hide()
            end
        end
    end
end

function CopyFrame:FlashCopyFeedback()
    if not self.feedbackText then
        return
    end
    self.feedbackText:SetText(L.COPY_COPIED_FEEDBACK)
    self.feedbackText:Show()

    if self.feedbackTimer and self.feedbackTimer.Cancel then
        self.feedbackTimer:Cancel()
    end

    if ns.db and ns.db.autoCloseOnCopy then
        if C_Timer and C_Timer.NewTimer then
            self.feedbackTimer = C_Timer.NewTimer(0.35, function()
                if self.frame and self.frame:IsShown() then
                    self.frame:Hide()
                end
            end)
        else
            self.frame:Hide()
        end
    else
        if C_Timer and C_Timer.NewTimer then
            self.feedbackTimer = C_Timer.NewTimer(3.5, function()
                if self.feedbackText then
                    self.feedbackText:Hide()
                end
            end)
        end
    end
end

function CopyFrame:SelectAllText()
    if not self.editBox then
        return
    end
    self.editBox:SetFocus()
    self.editBox:HighlightText(0, -1)
    if self.scrollFrame then
        self.scrollFrame:SetVerticalScroll(0)
    end
end

function CopyFrame:RefreshExport()
    if not self.frame then
        self:BuildFrame()
    end

    local opts = ns.db or ns.DEFAULTS
    local fmt = self.currentFormat or opts.format or "markdown"
    local scope = self.currentScope or opts.exportScope or "full"
    local data = ns.CollectExportData(opts, scope)
    local text = ns.Formatters.Format(data, fmt, opts)

    self.currentExportText = text
    self.suppressTextChange = true
    self.editBox:SetText(text)
    self.suppressTextChange = false

    local width = math.max(300, (self.scrollFrame:GetWidth() or 580) - 20)
    self.editBox:SetWidth(width)

    local charDisplay = (data.character and data.character.name) or "Unknown"
    if data.character and data.character.className then
        charDisplay = charDisplay .. " (" .. data.character.className .. ")"
    end

    if data.scope == "full" then
        local talentSpent = (data.talents and data.talents.classTalents and data.talents.classTalents.totalSpent) or 0
        local activeQ = (data.quests and data.quests.activeCount) or 0
        local doneQ = (data.quests and data.quests.completed and data.quests.completed.count) or 0
        self.statusText:SetText(string.format(L.COPY_STATUS_SUMMARY_FULL,
            charDisplay, data.equippedCount or 0, talentSpent, activeQ, doneQ, #text))
    else
        self.statusText:SetText(string.format(L.COPY_STATUS_SUMMARY_GEAR,
            charDisplay, data.equippedCount or 0, #text))
    end

    if data.stats and data.stats.restricted then
        self.warningText:SetText(L.COPY_COMBAT_STATS_NOTE)
        self.warningText:Show()
    elseif data.hasUncachedItems then
        self.warningText:SetText(L.COPY_LOADING_HINT)
        self.warningText:Show()
    else
        self.warningText:Hide()
    end

    self:UpdateToggleButtons()
    self:UpdateInputHints()

    if self.scrollFrame then
        self.scrollFrame:SetVerticalScroll(0)
        if self.scrollFrame.UpdateScrollChildRect then
            self.scrollFrame:UpdateScrollChildRect()
        end
    end

    -- Pre-highlight text so user can immediately press Ctrl+C
    if not IsGamePadActive() then
        self:SelectAllText()
    end
end

function CopyFrame:ShowWithFormat(fmt, scope)
    if not self.frame then
        self:BuildFrame()
    end
    self.currentFormat = (fmt and ns.VALID_FORMATS[fmt]) and fmt or (ns.db and ns.db.format) or "markdown"
    self.currentScope = (scope and ns.VALID_SCOPES[scope]) and scope or (ns.db and ns.db.exportScope) or "full"
    self.feedbackText:Hide()
    self.keyboardNavActive = false
    self.frame:Show()
    self.frame:Raise()
    self:RefreshExport()
    self:SyncGamePadCapture()
end

function CopyFrame:IsShown()
    return self.frame and self.frame:IsShown() or false
end

local function CreateToggleButton(parent, label, width, onClick)
    local btn = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    btn:SetSize(width, 24)
    btn:SetText(label)
    btn:SetScript("OnClick", onClick)

    local activeBg = btn:CreateTexture(nil, "OVERLAY")
    activeBg:SetColorTexture(1.0, 0.82, 0.0, 0.24)
    activeBg:SetPoint("TOPLEFT", 2, -2)
    activeBg:SetPoint("BOTTOMRIGHT", -2, 2)
    activeBg:Hide()
    btn.ActiveBg = activeBg

    MarkFocusableForSmartNav(btn)
    return btn
end

function CopyFrame:BuildFrame()
    if self.frame then
        return
    end

    local f = CreateFrame("Frame", "GearCopyFrame", UIParent, "BackdropTemplate")
    f:SetSize(FRAME_WIDTH, FRAME_HEIGHT)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(selfFrame)
        selfFrame:StartMoving()
    end)
    f:SetScript("OnDragStop", function(selfFrame)
        selfFrame:StopMovingOrSizing()
    end)
    f:Hide()

    -- Register globally named frame in UISpecialFrames once so Escape closes it natively
    local alreadyRegistered = false
    if UISpecialFrames then
        for i = 1, #UISpecialFrames do
            if UISpecialFrames[i] == "GearCopyFrame" then
                alreadyRegistered = true
                break
            end
        end
        if not alreadyRegistered then
            table.insert(UISpecialFrames, "GearCopyFrame")
        end
    end

    -- Native Forever dialog border (`DialogBorderTranslucentTemplate`), with safe BackdropTemplate fallback
    if HasTemplate("DialogBorderTranslucentTemplate") then
        local border = CreateFrame("Frame", nil, f, "DialogBorderTranslucentTemplate")
        border:SetAllPoints(f)
        border:EnableMouse(false)
        border:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
        MarkIgnoredForSmartNav(border)
        f.Border = border
    elseif f.SetBackdrop then
        f:SetBackdrop({
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
            tile = true,
            tileSize = 32,
            edgeSize = 32,
            insets = { left = 8, right = 8, top = 8, bottom = 8 },
        })
        f:SetBackdropColor(0.06, 0.06, 0.08, 0.94)
    end

    -- Close button (top right)
    local closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -6)
    closeBtn:SetScript("OnClick", function()
        f:Hide()
    end)
    MarkFocusableForSmartNav(closeBtn)
    self.closeBtn = closeBtn

    -- Title
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    title:SetPoint("TOPLEFT", f, "TOPLEFT", 20, -18)
    title:SetPoint("RIGHT", closeBtn, "LEFT", -8, 0)
    title:SetJustifyH("LEFT")
    title:SetText(L.COPY_WINDOW_TITLE)

    -- Instruction line
    local instruction = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    instruction:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    instruction:SetPoint("RIGHT", f, "RIGHT", -20, 0)
    instruction:SetJustifyH("LEFT")
    instruction:SetTextColor(0.85, 0.92, 0.96, 1)
    instruction:SetText(L.COPY_INSTRUCTION)

    -- Scope switcher (left) & Format switcher (right)
    local function SwitchScope(scope)
        self.currentScope = scope
        if ns.db then
            ns.db.exportScope = scope
        end
        if ns.Options and ns.Options.SyncScope then
            ns.Options:SyncScope(scope)
        end
        self.feedbackText:Hide()
        self:RefreshExport()
    end

    local function SwitchFormat(fmt)
        self.currentFormat = fmt
        if ns.db then
            ns.db.format = fmt
        end
        if ns.Options and ns.Options.SyncFormat then
            ns.Options:SyncFormat(fmt)
        end
        self.feedbackText:Hide()
        self:RefreshExport()
    end

    local scopeFullBtn = CreateToggleButton(f, L.BTN_SCOPE_FULL, 122, function() SwitchScope("full") end)
    scopeFullBtn:SetPoint("TOPLEFT", instruction, "BOTTOMLEFT", 0, -10)
    self.scopeFullBtn = scopeFullBtn

    local scopeGearBtn = CreateToggleButton(f, L.BTN_SCOPE_GEAR, 94, function() SwitchScope("gear") end)
    scopeGearBtn:SetPoint("LEFT", scopeFullBtn, "RIGHT", 6, 0)
    self.scopeGearBtn = scopeGearBtn

    local fmtJsonBtn = CreateToggleButton(f, L.BTN_FORMAT_JSON, 72, function() SwitchFormat("json") end)
    fmtJsonBtn:SetPoint("TOPRIGHT", instruction, "BOTTOMRIGHT", 0, -10)
    self.fmtJsonBtn = fmtJsonBtn

    local fmtCompactBtn = CreateToggleButton(f, L.BTN_FORMAT_COMPACT, 88, function() SwitchFormat("compact") end)
    fmtCompactBtn:SetPoint("RIGHT", fmtJsonBtn, "LEFT", -6, 0)
    self.fmtCompactBtn = fmtCompactBtn

    local fmtMarkdownBtn = CreateToggleButton(f, L.BTN_FORMAT_MARKDOWN, 96, function() SwitchFormat("markdown") end)
    fmtMarkdownBtn:SetPoint("RIGHT", fmtCompactBtn, "LEFT", -6, 0)
    self.fmtMarkdownBtn = fmtMarkdownBtn

    -- Status summary line below toggles
    local statusText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    statusText:SetPoint("TOPLEFT", scopeFullBtn, "BOTTOMLEFT", 2, -8)
    statusText:SetPoint("RIGHT", f, "RIGHT", -20, 0)
    statusText:SetJustifyH("LEFT")
    statusText:SetTextColor(0.78, 0.82, 0.85, 1)
    self.statusText = statusText

    -- Warning / combat note line (hidden unless needed)
    local warningText = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    warningText:SetPoint("TOPLEFT", statusText, "BOTTOMLEFT", 0, -4)
    warningText:SetPoint("RIGHT", f, "RIGHT", -20, 0)
    warningText:SetJustifyH("LEFT")
    warningText:SetTextColor(1.0, 0.78, 0.25, 1)
    warningText:Hide()
    self.warningText = warningText

    -- Scrollable text inset container
    local textContainer = CreateFrame("Frame", nil, f, "BackdropTemplate")
    textContainer:SetPoint("TOPLEFT", scopeFullBtn, "BOTTOMLEFT", 0, -38)
    textContainer:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -20, 74)
    if textContainer.SetBackdrop then
        textContainer:SetBackdrop({
            bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true,
            tileSize = 16,
            edgeSize = 14,
            insets = { left = 4, right = 4, top = 4, bottom = 4 },
        })
        textContainer:SetBackdropColor(0.04, 0.05, 0.07, 0.92)
        textContainer:SetBackdropBorderColor(0.45, 0.45, 0.50, 0.9)
    end
    self.textContainer = textContainer

    -- ScrollFrame (prefer Forever's MinimalScrollBar + ScrollUtil, fallback to UIPanelScrollFrameTemplate)
    local scrollFrame
    if HasTemplate("MinimalScrollBar") and ScrollUtil and ScrollUtil.InitScrollFrameWithScrollBar then
        scrollFrame = CreateFrame("ScrollFrame", nil, textContainer)
        scrollFrame:SetPoint("TOPLEFT", textContainer, "TOPLEFT", 6, -6)
        scrollFrame:SetPoint("BOTTOMRIGHT", textContainer, "BOTTOMRIGHT", -24, 6)

        local scrollBar = CreateFrame("EventFrame", nil, textContainer, "MinimalScrollBar")
        scrollBar:SetPoint("TOPLEFT", scrollFrame, "TOPRIGHT", 6, 0)
        scrollBar:SetPoint("BOTTOMLEFT", scrollFrame, "BOTTOMRIGHT", 6, 0)
        ScrollUtil.InitScrollFrameWithScrollBar(scrollFrame, scrollBar)
        self.scrollBar = scrollBar
    else
        scrollFrame = CreateFrame("ScrollFrame", "GearCopyScrollFrame", textContainer, "UIPanelScrollFrameTemplate")
        scrollFrame:SetPoint("TOPLEFT", textContainer, "TOPLEFT", 6, -6)
        scrollFrame:SetPoint("BOTTOMRIGHT", textContainer, "BOTTOMRIGHT", -28, 6)
    end

    scrollFrame:EnableMouseWheel(true)
    scrollFrame:SetScript("OnMouseWheel", function(sf, delta)
        local curr = sf:GetVerticalScroll() or 0
        local maxScroll = sf:GetVerticalScrollRange() or 0
        local nextVal = curr - (delta * SCROLL_STEP)
        if nextVal < 0 then
            nextVal = 0
        elseif nextVal > maxScroll then
            nextVal = maxScroll
        end
        sf:SetVerticalScroll(nextVal)
    end)
    self.scrollFrame = scrollFrame

    -- Multi-line EditBox inside ScrollFrame
    local editBox = CreateFrame("EditBox", nil, scrollFrame)
    editBox:SetMultiLine(true)
    editBox:SetAutoFocus(false)
    editBox:SetFontObject("ChatFontNormal")
    editBox:SetMaxLetters(0)
    editBox:SetTextInsets(8, 8, 8, 8)
    editBox:SetWidth(FRAME_WIDTH - 80)
    editBox:SetScript("OnEscapePressed", function()
        f:Hide()
    end)
    editBox:SetScript("OnTextChanged", function(eb, userInput)
        if userInput and not self.suppressTextChange and self.currentExportText then
            self.suppressTextChange = true
            eb:SetText(self.currentExportText)
            self.suppressTextChange = false
            eb:HighlightText(0, -1)
        end
        if scrollFrame.UpdateScrollChildRect then
            scrollFrame:UpdateScrollChildRect()
        end
    end)
    editBox:SetScript("OnKeyDown", function(_, key)
        if key == "C" and ((IsControlKeyDown and IsControlKeyDown()) or (IsMetaKeyDown and IsMetaKeyDown())) then
            self:FlashCopyFeedback()
        elseif key == "TAB" then
            self.keyboardNavActive = true
            self:MoveFocus("right")
        end
    end)
    editBox:SetScript("OnMouseUp", function()
        self.showFocusVisual = false
        self:UpdateFocusVisual()
    end)
    scrollFrame:SetScrollChild(editBox)
    self.editBox = editBox

    textContainer:EnableMouse(true)
    textContainer:SetScript("OnMouseDown", function()
        self:SelectAllText()
    end)

    -- Copy feedback banner
    local feedbackText = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    feedbackText:SetPoint("TOPLEFT", textContainer, "BOTTOMLEFT", 2, -6)
    feedbackText:SetPoint("RIGHT", f, "RIGHT", -20, 0)
    feedbackText:SetJustifyH("LEFT")
    feedbackText:SetTextColor(0.25, 0.95, 0.45, 1)
    feedbackText:Hide()
    self.feedbackText = feedbackText

    -- Bottom action buttons
    local selectAllBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    selectAllBtn:SetSize(110, 24)
    selectAllBtn:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 20, 30)
    selectAllBtn:SetText(L.BTN_SELECT_ALL)
    selectAllBtn:SetScript("OnClick", function()
        self:SelectAllText()
    end)
    MarkFocusableForSmartNav(selectAllBtn)
    self.selectAllBtn = selectAllBtn

    local refreshBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    refreshBtn:SetSize(96, 24)
    refreshBtn:SetPoint("LEFT", selectAllBtn, "RIGHT", 8, 0)
    refreshBtn:SetText(L.BTN_REFRESH)
    refreshBtn:SetScript("OnClick", function()
        self.feedbackText:Hide()
        self:RefreshExport()
    end)
    MarkFocusableForSmartNav(refreshBtn)
    self.refreshBtn = refreshBtn

    local optionsBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    optionsBtn:SetSize(96, 24)
    optionsBtn:SetPoint("LEFT", refreshBtn, "RIGHT", 8, 0)
    optionsBtn:SetText(L.BTN_OPTIONS)
    optionsBtn:SetScript("OnClick", function()
        ns.OpenOptions()
    end)
    MarkFocusableForSmartNav(optionsBtn)
    self.optionsBtn = optionsBtn

    local closeBottomBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    closeBottomBtn:SetSize(96, 24)
    closeBottomBtn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -20, 30)
    closeBottomBtn:SetText(L.BTN_CLOSE)
    closeBottomBtn:SetScript("OnClick", function()
        f:Hide()
    end)
    MarkFocusableForSmartNav(closeBottomBtn)
    self.closeBottomBtn = closeBottomBtn

    -- Input hint footer (keyboard vs gamepad)
    local hintText = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hintText:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 20, 12)
    hintText:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -20, 12)
    hintText:SetJustifyH("CENTER")
    hintText:SetText(L.HINT_KEYBOARD)
    self.hintText = hintText

    -- Focus ring & explicit controller navigation graph
    self.focusRing = CreateFocusRing(f)
    self.padPressCount = 0
    self.activePadPress = nil

    self.navNodes = {
        scopeFull = {
            widget = scopeFullBtn,
            right = "scopeGear",
            down = "preview",
            onActivate = function() scopeFullBtn:Click() end,
        },
        scopeGear = {
            widget = scopeGearBtn,
            left = "scopeFull",
            right = "fmtMarkdown",
            down = "preview",
            onActivate = function() scopeGearBtn:Click() end,
        },
        fmtMarkdown = {
            widget = fmtMarkdownBtn,
            left = "scopeGear",
            right = "fmtCompact",
            down = "preview",
            onActivate = function() fmtMarkdownBtn:Click() end,
        },
        fmtCompact = {
            widget = fmtCompactBtn,
            left = "fmtMarkdown",
            right = "fmtJson",
            down = "preview",
            onActivate = function() fmtCompactBtn:Click() end,
        },
        fmtJson = {
            widget = fmtJsonBtn,
            left = "fmtCompact",
            right = "closeTop",
            down = "preview",
            onActivate = function() fmtJsonBtn:Click() end,
        },
        closeTop = {
            widget = closeBtn,
            left = "fmtJson",
            down = "preview",
            onActivate = function() f:Hide() end,
        },
        preview = {
            widget = textContainer,
            up = "scopeFull",
            down = "selectAll",
            onActivate = function() self:SelectAllText() end,
        },
        selectAll = {
            widget = selectAllBtn,
            up = "preview",
            right = "refresh",
            onActivate = function() self:SelectAllText() end,
        },
        refresh = {
            widget = refreshBtn,
            up = "preview",
            left = "selectAll",
            right = "options",
            onActivate = function() refreshBtn:Click() end,
        },
        options = {
            widget = optionsBtn,
            up = "preview",
            left = "refresh",
            right = "closeBottom",
            onActivate = function() optionsBtn:Click() end,
        },
        closeBottom = {
            widget = closeBottomBtn,
            up = "preview",
            left = "options",
            onActivate = function() f:Hide() end,
        },
    }

    -- Paired gamepad down/up handling (avoids orphan releases and double-firing)
    f:SetScript("OnGamePadButtonDown", function(_, button)
        self.padPressCount = (self.padPressCount or 0) + 1
        if button == "PADDUP" then
            self:MoveFocus("up")
        elseif button == "PADDDOWN" then
            self:MoveFocus("down")
        elseif button == "PADDLEFT" then
            self:MoveFocus("left")
        elseif button == "PADDRIGHT" then
            self:MoveFocus("right")
        elseif button == "PAD1" or button == "PAD2" then
            self.activePadPress = button
        end
    end)

    f:SetScript("OnGamePadButtonUp", function(_, button)
        if not self.activePadPress or self.activePadPress ~= button then
            return
        end
        self.activePadPress = nil
        if button == "PAD1" then
            self:ActivateFocused()
        elseif button == "PAD2" then
            f:Hide()
        end
    end)

    -- Installing gamepad scripts can implicitly enable capture; disable until shown in gamepad mode
    if not (InCombatLockdown and InCombatLockdown()) and f.EnableGamePadButton then
        f:EnableGamePadButton(false)
    end
    self.gamepadCapturing = false

    f:SetScript("OnHide", function()
        self.activePadPress = nil
        self.showFocusVisual = false
        self.keyboardNavActive = false
        self:UpdateFocusVisual()
        if self.feedbackTimer and self.feedbackTimer.Cancel then
            self.feedbackTimer:Cancel()
            self.feedbackTimer = nil
        end
        if not (InCombatLockdown and InCombatLockdown()) and f.EnableGamePadButton then
            f:EnableGamePadButton(false)
        end
        self.gamepadCapturing = false
    end)

    self.frame = f
end

function CopyFrame:Init()
    local evt = CreateFrame("Frame")
    evt:RegisterEvent("GAME_PAD_ACTIVE_CHANGED")
    evt:RegisterEvent("PLAYER_REGEN_ENABLED")
    evt:SetScript("OnEvent", function()
        if self.frame and self.frame:IsShown() then
            self:UpdateInputHints()
        end
    end)
end
