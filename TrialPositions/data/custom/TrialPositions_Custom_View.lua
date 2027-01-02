-- TrialPositions_Custom_View.lua
-- Custom assignment list rows, tab controls and position interactions.

local TP = TrialPositions
local Model = TP.Custom.Model
local ROLE_LABELS = Model.ROLE_LABELS
local normalizeRequiredRole = Model.normalizeRequiredRole
local ensureAssignmentTable = Model.ensureAssignmentTable
local NON_TRIALS_KEY = TP.NON_TRIALS_KEY
local MISSING = "@Missing"
local customThemedFont = TP.GetThemedFont
local customPlainFont = TP.GetPlainThemedFont

local function createRow(parent, text, y, palette, active, width, callback, poolUI, poolKey, x, subtitle)
    local button = poolUI and poolUI:AcquireListControl(parent, CT_BUTTON, poolKey)
        or WINDOW_MANAGER:CreateControl(nil, parent, CT_BUTTON)
    local hasSubtitle = type(subtitle) == "string" and subtitle ~= ""
    local rowHeight = hasSubtitle and 50 or 26
    button:SetDimensions(width or 260, rowHeight)
    if width and width >= 240 then button.tpPanelWidthMode = "full" end
    button:SetAnchor(TOPLEFT, parent, TOPLEFT, tonumber(x) or 0, y)
    button:SetMouseEnabled(true)
    if button.SetClickSound then button:SetClickSound("Click") end

    local bg = button.rowBg
    if not bg then
        bg = WINDOW_MANAGER:CreateControl(nil, button, CT_BACKDROP)
        bg:SetAnchorFill(button)
        button.rowBg = bg
    end
    bg:SetEdgeTexture(nil, 1, 1, 1)

    local label = button.label
    if not label then
        label = WINDOW_MANAGER:CreateControl(nil, button, CT_LABEL)
        button.label = label
    end
    if label.ClearAnchors then label:ClearAnchors() end
    if hasSubtitle then
        label:SetAnchor(TOPLEFT, button, TOPLEFT, 12, 1)
        label:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, -6, -22)
    else
        label:SetAnchor(TOPLEFT, button, TOPLEFT, 12, 0)
        label:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, -6, 0)
    end
    label:SetFont(customPlainFont("ZoFontWinH4"))
    label:SetText(text)
    label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)

    local subtitleLabel = button.subtitleLabel
    if hasSubtitle then
        if not subtitleLabel then
            subtitleLabel = WINDOW_MANAGER:CreateControl(nil, button, CT_LABEL)
            button.subtitleLabel = subtitleLabel
        end
        if subtitleLabel.ClearAnchors then subtitleLabel:ClearAnchors() end
        subtitleLabel:SetAnchor(TOPLEFT, button, TOPLEFT, 12, 25)
        subtitleLabel:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, -6, -1)
        subtitleLabel:SetFont(customPlainFont("ZoFontGameSmall"))
        subtitleLabel:SetText(subtitle)
        subtitleLabel:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        subtitleLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        subtitleLabel:SetHidden(false)
    elseif subtitleLabel then
        subtitleLabel:SetHidden(true)
    end

    button.tpRowActive = active == true
    button.tpRowHovered = false
    local function applyRowVisual(control, hovered)
        local currentPalette = TP.UI and TP.UI.GetPalette and TP.UI:GetPalette() or palette
        if hovered then
            control.rowBg:SetCenterColor(unpack(currentPalette.hoverRow))
            control.rowBg:SetEdgeColor(unpack(currentPalette.hoverEdge))
            control.label:SetColor(unpack(currentPalette.hoverText))
            if control.subtitleLabel and not control.subtitleLabel:IsHidden() then
                control.subtitleLabel:SetColor(unpack(currentPalette.hoverText))
            end
        elseif control.tpRowActive then
            control.rowBg:SetCenterColor(unpack(currentPalette.activeRow))
            control.rowBg:SetEdgeColor(unpack(currentPalette.activeEdge))
            control.label:SetColor(unpack(currentPalette.activeText))
            if control.subtitleLabel and not control.subtitleLabel:IsHidden() then
                control.subtitleLabel:SetColor(unpack(currentPalette.activeText))
            end
        else
            control.rowBg:SetCenterColor(unpack(currentPalette.row))
            control.rowBg:SetEdgeColor(unpack(currentPalette.rowEdge))
            control.label:SetColor(unpack(currentPalette.text))
            if control.subtitleLabel and not control.subtitleLabel:IsHidden() then
                control.subtitleLabel:SetColor(unpack(currentPalette.section))
            end
        end
    end
    applyRowVisual(button, false)
    button:SetHandler("OnMouseEnter", function(self)
        self.tpRowHovered = true
        applyRowVisual(self, true)
    end)
    button:SetHandler("OnMouseExit", function(self)
        self.tpRowHovered = false
        applyRowVisual(self, false)
    end)
    button:SetHandler("OnMouseUp", function(control, mouseButton, upInside)
        if upInside and callback then callback(control, mouseButton) end
    end)
    return button
end

local function addAssignmentTabs(UI)

    if UI.activeTab == "nonTrials" or UI.activeTab == nil then
        UI.activeTab = "builtIn"
    end

    local function applyTabAppearance(button, hovered)
        local palette = UI:GetPalette()
        local active = button.tab == UI.activeTab
        local bgColor, edgeColor, textColor
        if hovered then
            bgColor, edgeColor, textColor = palette.hoverRow, palette.hoverEdge, palette.hoverText
        elseif active then
            bgColor, edgeColor, textColor = palette.activeRow, palette.activeEdge, palette.text
        else
            bgColor, edgeColor, textColor = palette.row, palette.rowEdge, palette.text
        end
        button.bg:SetCenterColor(unpack(bgColor))
        button.bg:SetEdgeColor(unpack(edgeColor))
        button.text:SetColor(unpack(textColor))
        TP.SetListFont(button.text, customThemedFont("BOLD_FONT", 12))
    end

    local function ensureAppearanceButton()
        if UI.appearanceButton then return UI.appearanceButton end
        local button = WINDOW_MANAGER:CreateControl(nil, UI.window, CT_BUTTON)
        button:SetDimensions(26, 24)
        button:SetMouseEnabled(true)
        if button.SetClickSound then button:SetClickSound("Click") end
        button:SetHidden(true)
        local bg = WINDOW_MANAGER:CreateControl(nil, button, CT_BACKDROP)
        bg:SetAnchorFill(button)
        bg:SetEdgeTexture(nil, 1, 1, 1)
        bg:SetDrawLevel(7)
        local icon = WINDOW_MANAGER:CreateControl(nil, button, CT_TEXTURE)
        icon:SetDimensions(19, 19)
        icon:SetAnchor(CENTER, button, CENTER, 0, 0)
        icon:SetTexture("TrialPositions/data/textures/appearance_settings.dds")
        icon:SetDrawLevel(8)
        icon:SetMouseEnabled(false)
        if icon.SetAlpha then icon:SetAlpha(1) end
        button.bg, button.icon = bg, icon
        button:SetHandler("OnMouseEnter", function(control)
            local palette = UI:GetPalette()
            control.bg:SetCenterColor(unpack(palette.hoverRow))
            control.bg:SetEdgeColor(unpack(palette.hoverEdge))
            control.icon:SetColor(UI:GetReadableIconColor(
                palette.hoverRow, palette.hoverText or palette.text))
            if control.icon.SetAlpha then control.icon:SetAlpha(1) end
        end)
        button:SetHandler("OnMouseExit", function(control)
            local palette = UI:GetPalette()
            control.bg:SetCenterColor(unpack(palette.row))
            control.bg:SetEdgeColor(unpack(palette.rowEdge))
            control.icon:SetColor(UI:GetReadableIconColor(palette.row, palette.text))
            if control.icon.SetAlpha then control.icon:SetAlpha(1) end
        end)
        button:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
            if mouseButton ~= MOUSE_BUTTON_INDEX_LEFT or not upInside then return end
            local appearance = TP.AppearanceWindow
            if appearance and not appearance:IsHidden() then
                if TP.UI and TP.UI.HideChildWindow then
                    TP.UI:HideChildWindow(appearance)
                else
                    appearance:SetHidden(true)
                end
                return
            end
            if TP.OpenSettings then TP.OpenSettings() end
        end)
        UI.appearanceButton = button
        return button
    end

    local function layoutTabs()
        local panelWidth = UI.window.GetWidth and UI.window:GetWidth() or 280
        local panelInset = tonumber(UI.PANEL_SIDE_INSET) or 8
        UI:LayoutWeightedPanelRow(UI.window, UI.customTabButtons or {},
            { 2, 1 }, math.max(120, panelWidth - (panelInset * 2)), panelInset, 40)
        local button = ensureAppearanceButton()
        button:ClearAnchors()
        button:SetAnchor(BOTTOMRIGHT, UI.window, BOTTOMRIGHT, -panelInset, -5)
        button:SetDimensions(30, 28)
        button:SetDrawLevel(6)
    end

    if UI.customTabButtons then
        local buttons = UI.customTabButtons
        local hasCurrentTabs = #buttons == 2
            and buttons[1] and buttons[2]
            and buttons[1].tab == "builtIn" and buttons[2].tab == "custom"
        if hasCurrentTabs then
            buttons[1].tpWidthWeight = 2
            buttons[2].tpWidthWeight = 1
            if buttons[1].text then buttons[1].text:SetText("YOUR ASSIGNMENTS") end
            layoutTabs()
            return
        end
        for _, button in ipairs(buttons) do
            if button and button.SetHidden then button:SetHidden(true) end
        end
    end

    UI.customTabButtons = {}
    local panelInset = tonumber(UI.PANEL_SIDE_INSET) or 8
    local contentViewport = UI.scrollViewport or UI.container
    contentViewport:ClearAnchors()
    contentViewport:SetAnchor(TOPLEFT, UI.window, TOPLEFT, panelInset, 66)

    local function addTab(label, tab)
        local button = WINDOW_MANAGER:CreateControl(nil, UI.window, CT_BUTTON)
        button:SetDimensions(1, 26)
        button:SetAnchor(TOPLEFT, UI.window, TOPLEFT, panelInset, 40)
        button:SetMouseEnabled(true)
        if button.SetClickSound then button:SetClickSound("Click") end
        local bg = WINDOW_MANAGER:CreateControl(nil, button, CT_BACKDROP)
        bg:SetAnchorFill(button)
        bg:SetEdgeTexture(nil, 1, 1, 1)
        local text = WINDOW_MANAGER:CreateControl(nil, button, CT_LABEL)
        text:SetAnchorFill(button)
        TP.SetListFont(text, customThemedFont("BOLD_FONT", 12))
        text:SetText(label)
        text:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        text:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        button.bg, button.text, button.tab = bg, text, tab
        button.tpWidthWeight = tab == "builtIn" and 2 or 1
        button:SetHandler("OnMouseEnter", function(self) applyTabAppearance(self, true) end)
        button:SetHandler("OnMouseExit", function(self) applyTabAppearance(self, false) end)
        button:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
            if mouseButton ~= MOUSE_BUTTON_INDEX_LEFT or not upInside then return end
            if UI.activeTab == tab then return end
            if UI.activeTab == "builtIn" then UI:SaveMyAssignmentsScrollPosition() end
            if UI.OnMainTabChanged then
                UI:OnMainTabChanged()
            elseif UI.HideTransientPopups then
                UI:HideTransientPopups()
            end
            UI.activeTab = tab
            UI:ResetMainListScrollPosition()
            UI:PopulateMechanicList()
        end)
        table.insert(UI.customTabButtons, button)
    end

    addTab("YOUR ASSIGNMENTS", "builtIn")
    addTab("MANAGE", "custom")
    layoutTabs()

    function UI:UpdateCustomTabAppearance()
        for _, button in ipairs(self.customTabButtons or {}) do
            applyTabAppearance(button, false)
        end
        local isManageTab = self.activeTab == "custom"
        if self.versionLabel then self.versionLabel:SetHidden(not isManageTab) end
        if self.feedbackButton then self.feedbackButton:SetHidden(not isManageTab) end
        local button = self.appearanceButton
        if button then
            local palette = self:GetPalette()
            button.bg:SetCenterColor(unpack(palette.row))
            button.bg:SetEdgeColor(unpack(palette.rowEdge))
            button.icon:SetColor(UI:GetReadableIconColor(palette.row, palette.text))
            if button.icon.SetAlpha then button.icon:SetAlpha(1) end
            button:SetHidden(not isManageTab)
        end
    end
    UI:UpdateCustomTabAppearance()
end

local function getSelectedCustomMechanicId(UI, trialKey)
    if trialKey == NON_TRIALS_KEY then return UI.nonTrialsLastMechanicId end
    return UI.customLastMechanicId
end

local function setSelectedCustomMechanicId(UI, trialKey, mechanicId)
    if trialKey == NON_TRIALS_KEY then
        UI.nonTrialsLastMechanicId = mechanicId
    else
        UI.customLastMechanicId = mechanicId
    end
end

local function showCustomAssignment(UI, trialKey, mechanicId, shuffle, unlockOverrides)
    local message = TP.AssignCustomMechanic(trialKey, mechanicId, true,
        shuffle, shuffle, unlockOverrides, UI:ShowsSendButton())
    TP.lastMechanicShown = nil
    setSelectedCustomMechanicId(UI, trialKey, mechanicId)
    UI:PopulateMechanicList()
    if message then TP.StartChatMessage(message, CHAT_CHANNEL_PARTY, nil, trialKey, mechanicId) end
end

local function onCustomMechanicMouseUp(control, mouseButton, upInside)
    local row = control.tpBinding
    local UI, trialKey, mechanicId = row.UI, row.trialKey, row.mechanicId
    if not upInside or mouseButton ~= MOUSE_BUTTON_INDEX_LEFT then return end

    if getSelectedCustomMechanicId(UI, trialKey) == mechanicId then

        UI.assignmentsManuallyCollapsed = true
        setSelectedCustomMechanicId(UI, trialKey, nil)
        TP.lastMechanicShown = nil
        TP.lastCustomMechanicShown = nil
        TP.InvalidateGroupSnapshot()
        UI:PopulateMechanicList()
        return
    end

    UI.assignmentsManuallyCollapsed = false
    TP.InvalidateGroupSnapshot()
    showCustomAssignment(UI, trialKey, mechanicId, false, false)
end

local function createAssignmentMechanicRow(UI, trialKey, mechanic, y, palette, pool)
    local mechanicId = mechanic.id
    local active = getSelectedCustomMechanicId(UI, trialKey) == mechanicId
    local title = mechanic.title or "Untitled"

    local button, binding = UI:CreateAssignmentTitleRow(pool, "customAssignmentMechanicRow",
        "custom-row:" .. tostring(trialKey) .. ":" .. tostring(mechanicId),
        y, title, active, palette, onCustomMechanicMouseUp)

    if active and UI.ShowAssignmentChatAction then
        UI:ShowAssignmentShuffleAction(button, function(mouseButton)
            local unlockOverrides = mouseButton == MOUSE_BUTTON_INDEX_RIGHT
            showCustomAssignment(UI, trialKey, mechanicId, true, unlockOverrides)
        end, palette)
        UI:ShowAssignmentChatAction(button, function()
            TP.PrintCustomAssignments(trialKey, mechanicId)
        end, palette)
    end

    binding.UI = UI
    binding.trialKey = trialKey
    binding.mechanicId = mechanicId
    binding.palette = palette
    return button
end

local function createCustomAssignmentPositionLabel(UI, trialKey, mechanic, slotIndex, assignment, y, palette, largeText, readOnly, parentOverride, poolKeyOverride, compactRoleLabels, poolUI)
    local mechanicId = mechanic.id
    local definition = mechanic.positions[slotIndex]
    local assignedName = assignment.name or MISSING
    local requiredRoleName = ROLE_LABELS[normalizeRequiredRole(definition.role)]
    local positionName = definition.name
    local labelPoolKey = poolKeyOverride
        or (largeText and "customAssignmentPositionLabel" or "customOrganizerPositionLabel")
    local labelParent = parentOverride or UI.container
    local label, baseColor = UI:CreateAssignmentSlotLabel(labelParent, poolUI, labelPoolKey,
        "custom-position:" .. tostring(trialKey) .. ":" .. tostring(mechanicId) .. ":" .. tostring(slotIndex),
        y, parentOverride and 48 or 25, largeText and 23 or 18,
        customThemedFont("MEDIUM_FONT", largeText and 14 or 12),
        assignment, assignedName, positionName, requiredRoleName, palette, compactRoleLabels == true,
        parentOverride and 540 or nil)
    local dragContextKey = not readOnly and ("custom:" .. tostring(trialKey) .. ":" .. tostring(mechanicId))
    local binding = UI:BindAssignmentSlot(label, "custom")
    binding.UI = UI
    binding.readOnly = readOnly
    binding.dragContextKey = dragContextKey
    binding.trialKey = trialKey
    binding.mechanicId = mechanicId
    binding.slotIndex = slotIndex
    binding.assignedName = assignedName
    binding.assignment = assignment
    binding.definition = definition
    binding.positionName = positionName
    binding.requiredRoleName = requiredRoleName
    binding.mechanic = mechanic
    binding.palette = palette
    binding.baseColor = baseColor
    return label
end

local function appendCustomAssignmentsSection(UI, trialKey, startY, showEmpty, inline, drawBuiltin, items, clearInHeading)
    items = items or UI:AssignmentList(trialKey)
    local visibleCount = #items
    local palette = UI:GetPalette()
    local y = startY

    if inline and not clearInHeading then y = y + 6 end
    if inline and visibleCount == 0 and #TP.GetCustomMechanics(trialKey) == 0 then
        local description = UI:AcquireListControl(UI.container, CT_LABEL, "nonTrialsDescription")
        description:SetAnchor(TOPLEFT, UI.container, TOPLEFT, 8, y)
        description.tpLayoutHeight = 34
        description.tpPanelWidthMode = "innerLabel"
        TP.SetListFont(description, customThemedFont("MEDIUM_FONT", 12))
        description:SetText("Use this area for custom non-Trial assignments\nlike dungeons and achievements.")
        description:SetColor(unpack(palette.text))
        description:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        table.insert(UI.buttons, description)
        y = y + 38
    end

    if visibleCount == 0 then
        local empty = UI:AcquireListControl(UI.container, CT_LABEL, "customListEmptyState")
        empty:SetAnchor(TOPLEFT, UI.container, TOPLEFT, 8, y)
        local builtins = TP.GetMechanicOrder(TP.GetCustomTrialZoneId(trialKey)) or {}
        local hasAssignments = #builtins > 0 or #TP.GetCustomMechanics(trialKey) > 0
        empty.tpLayoutHeight = 40
        empty.tpPanelWidthMode = "innerLabel"
        empty:SetDimensions(244, empty.tpLayoutHeight)
        TP.SetListFont(empty, customThemedFont("MEDIUM_FONT", 14))
        empty:SetText(hasAssignments and "All assignments hidden.\nManage > Organize"
            or "No assignments yet.\nManage > + Create Custom")
        empty:SetColor(unpack(palette.text))
        table.insert(UI.buttons, empty)
        y = y + empty.tpLayoutHeight + 4
    end

    local rows = {}
    local selectedId = getSelectedCustomMechanicId(UI, trialKey)
    local canVirtualize = UI.scrollViewport and UI.scrollArea
    if canVirtualize and not UI.customTitleList then
        UI.customTitleList = TP.VirtualList.New(UI.window, UI, function(_, record)
            local released = record[1].control
            for index = #UI.buttons, 1, -1 do
                if UI.buttons[index] == released then table.remove(UI.buttons, index); break end
            end
        end, function()
            UI.panelMouseInteractionDirty = true
            UI:UpdatePanelMouseInteractionForUIMode()
        end)
    end
    for index, item in ipairs(items) do
        if item.sectionGap then y = y + 10 end
        if item.heading then
            local heading = UI:AcquireListControl(UI.container, CT_LABEL, "assignmentBoss")
            heading:SetAnchor(TOPLEFT, UI.container, TOPLEFT, 4, y + 3)
            heading.tpPanelWidthMode = index == 1 and clearInHeading and "headingWithClear" or "innerLabel"
            heading.tpLayoutHeight = 22
            TP.SetListFont(heading, customThemedFont("BOLD_FONT", 15))
            if heading.SetWrapMode and TEXT_WRAP_MODE_ELLIPSIS then
                heading:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
            end
            heading:SetText(item.heading)
            heading:SetColor(unpack(palette.zoneText))
            heading:SetMouseEnabled(false)
            table.insert(UI.buttons, heading)
            y = y + 28
        elseif item.builtin then
            y = drawBuiltin(item.builtin, y)
        else
            local mechanic = item.custom
            local mechanicId = mechanic.id
            local active = selectedId == mechanicId
            if active or not canVirtualize then
                table.insert(UI.buttons, createAssignmentMechanicRow(UI, trialKey, mechanic, y, palette))
            else
                TP.VirtualList.AddRow(rows, {mechanic = mechanic},
                    "custom-row:" .. tostring(trialKey) .. ":" .. tostring(mechanicId), y, 31)
            end
            y = y + (inline and 34 or 38)

            if active then
                local assignments = ensureAssignmentTable(trialKey, mechanic)
                for slotIndex, assignment in ipairs(assignments) do
                    local label = createCustomAssignmentPositionLabel(UI, trialKey, mechanic,
                        slotIndex, assignment, y, palette, true, false, nil, nil, true)
                    table.insert(UI.buttons, label)
                    y = y + 21
                end
                y = y + 6
            end
        end
    end
    if canVirtualize then
        UI.customTitleList.rebuilding = true
        UI.customTitleList:SetRows(rows, function(item, pool)
            local button = createAssignmentMechanicRow(UI, trialKey, item.mechanic, item.tpScrollAnchorY, palette, pool)
            button:SetDimensions(UI.container:GetWidth(), 31)
            button.tpVirtualTitle = true
            table.insert(UI.buttons, button)
        end)
    end
    return y, y - startY
end

TP.Custom.View = {
    createRow = createRow,
    addAssignmentTabs = addAssignmentTabs,
    getSelectedCustomMechanicId = getSelectedCustomMechanicId,
    createCustomAssignmentPositionLabel = createCustomAssignmentPositionLabel,
    appendCustomAssignmentsSection = appendCustomAssignmentsSection,
}
