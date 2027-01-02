-- TrialPositions_UI_Assignments.lua
-- Assignment context menus, row handlers and trial rendering.

local TP = TrialPositions
local UI = TP.UI
local getThemedFont = TP.GetThemedFont

function UI:FormatManualAssignmentCandidate(candidate, requiredRoleId, requiredRoleLabel)
    local actualRoleLabel = candidate.roleLabel or "Role unknown"
    local label = string.format("%s [%s]", candidate.name, actualRoleLabel)
    local enforceRole = requiredRoleLabel ~= "Any"
    local roleMismatch = enforceRole and candidate.roleId ~= requiredRoleId

    if enforceRole then
        if not candidate.roleId then
            label = label .. string.format(" (%s slot not verified)", requiredRoleLabel)
        elseif roleMismatch then
            label = label .. string.format(" (not %s slot)", requiredRoleLabel)
        end
    end
    if candidate.isDead then
        label = label .. " (dead)"
    end

    local tone = roleMismatch and "warning" or (candidate.isDead and "muted" or nil)
    return label, tone
end

function UI:ShowAssignmentPlayerContextMenu(context)
    if type(context) ~= "table" or type(context.playerName) ~= "string"
        or type(context.positionIndex) ~= "number" then
        return false
    end

    local playerName = context.playerName
    local positionName = context.positionName or "player"
    local currentRequiredRoleId = context.currentRequiredRoleId
    local currentRequiredRoleLabel = context.currentRequiredRoleLabel or "DD"
    local currentLocked = context.currentLocked == true
    local positions = context.positions or {}
    local playerUnitTag = TP.GetUnitTagByName(playerName)
    local playerRoleId = playerUnitTag and TP.GetGroupMemberRole(playerUnitTag) or nil
    local candidates = TP.GetManualAssignmentCandidates(playerName)
    local entries = {}
    local lockedPlayers = {}

    for _, position in ipairs(positions) do
        if position.locked and position.playerName and position.playerName ~= "@Missing" then
            lockedPlayers[position.playerName] = true
        end
    end

    if IsUnitGroupLeader("player") then
        table.insert(entries, {
            label = "Kick " .. playerName .. " From Group",
            tone = "danger",
            callback = function()
                local unitTag = TP.GetUnitTagByName(playerName)
                if not unitTag then
                    TP.NotifyWarning("TP-GROUP-001")
                    return
                end
                GroupKick(unitTag)
            end,
        })
        table.insert(entries, {separator = true})
    end

    table.insert(entries, {
        label = currentLocked and "Unlock player" or "Lock player",
        tone = currentLocked and "success" or "warning",
        callback = function()
            if context.onLockChanged then context.onLockChanged(not currentLocked) end
        end,
    })
    table.insert(entries, {
        label = currentLocked and "Remove this assignment (unlock first)" or "Remove this assignment",
        tone = "danger",
        disabled = currentLocked,
        callback = function()
            if context.onRemove then context.onRemove() end
        end,
    })
    local assignStart = #entries
    for _, position in ipairs(positions) do
        local targetIndex = position.index
        if targetIndex ~= context.positionIndex then
            if #entries == assignStart then table.insert(entries, {separator = true}) end
            local targetRoleLabel = position.requiredRoleLabel or "DD"
            local targetRoleId = position.requiredRoleId
            local enforceRole = targetRoleLabel ~= "Any" and targetRoleId ~= nil
            local roleMismatch = enforceRole and playerRoleId ~= nil and playerRoleId ~= targetRoleId
            local label = string.format("Assign to [%s] [%s slot]", position.name, targetRoleLabel)
            if enforceRole and playerRoleId == nil then
                label = label .. " (role unknown)"
            end
            table.insert(entries, {
                label = label,
                tone = roleMismatch and "warning" or nil,
                disabled = currentLocked or position.locked == true,
                callback = function()
                    if context.onAssign then context.onAssign(targetIndex) end
                end,
            })
        end
    end

    local replaceStart = #entries
    for _, candidate in ipairs(candidates) do
        if candidate.name ~= playerName then
            if #entries == replaceStart then table.insert(entries, {separator = true}) end
            local candidateName = candidate.name
            local candidateLabel, tone = self:FormatManualAssignmentCandidate(
                candidate, currentRequiredRoleId, currentRequiredRoleLabel)
            table.insert(entries, {
                label = "Replace with " .. candidateLabel,
                tone = tone,
                disabled = currentLocked or lockedPlayers[candidateName] == true,
                callback = function()
                    if context.onReplace then context.onReplace(candidateName) end
                end,
            })
        end
    end

    table.insert(entries, {separator = true})
    table.insert(entries, {
        label = "Whisper player",
        callback = function()
            if context.onWhisper then
                context.onWhisper()
            else
                local unitTag = TP.GetUnitTagByName(playerName)
                if unitTag then
                    TP.StartWhisperAssignment(playerName, positionName)
                else
                    TP.NotifyWarning("TP-GROUP-002")
                end
            end
        end,
    })

    self:ShowThemedMenu(context.anchorControl or GuiRoot, entries, {width = 380})
    return true
end

local function getSlotContext(row)
    if row.kind == "custom" then
        local mechanic = row.mechanic
        local trialKey, mechanicId = row.trialKey, row.mechanicId
        if not mechanic then return nil end
        local context = {
            index = row.slotIndex, name = row.assignedName, position = row.positionName,
            rows = TP.Custom.Model.ensureAssignmentTable(trialKey, mechanic),
            positions = mechanic.positions,
            roleAt = function(i) return TP.AssignmentRoleId(mechanic.positions[i].role) end,
            labelAt = function(i) return mechanic.positions[i].name end,
            assign = function(i, name) TP.OverrideCustomAssignment(trialKey, mechanicId, i, name, true) end,
            lock = function(i, locked) TP.SetCustomAssignmentLock(trialKey, mechanicId, i, locked) end,
            clear = function(i) TP.ClearCustomAssignment(trialKey, mechanicId, i) end,
        }
        return context
    end
    local zoneId, key = row.currentZoneId, row.mechName
    local positions = TP.GetMechanicPositions(zoneId, key) or {}
    local savedZone = TP.savedAssignments and TP.savedAssignments[zoneId]
    return {
        index = row.positionNumber, name = row.playerName, position = row.positionName,
        rows = savedZone and savedZone[key] or {}, positions = positions,
        roleAt = function(i) return TP.GetRequiredRoleForPosition(zoneId, key, i) end,
        labelAt = function(i) return positions[i] end,
        assign = function(i, name) TP.OverrideAssignment(zoneId, key, i, name, true, true) end,
        lock = function(i, locked) TP.SetAssignmentLocked(zoneId, key, i, locked) end,
        clear = function(i) TP.ClearBuiltInAssignment(zoneId, key, i) end,
    }
end

local function showSlotContextMenu(control, context)
    local positions = {}
    local roleId = context.roleAt(context.index)
    local entry = context.rows[context.index]
    for i in ipairs(context.positions) do
        local required = context.roleAt(i)
        local row = context.rows[i]
        positions[i] = {
            index = i, name = context.labelAt(i), requiredRoleId = required,
            requiredRoleLabel = TP.GetRoleLabelForRoleId(required) or "DD",
            locked = row and row.locked == true or false,
            playerName = row and row.name or nil,
        }
    end
    UI:ShowAssignmentPlayerContextMenu({
        playerName = context.name, positionName = context.position, positionIndex = context.index,
        anchorControl = control, currentLocked = entry and entry.locked == true or false,
        currentRequiredRoleId = roleId, currentRequiredRoleLabel = TP.GetRoleLabelForRoleId(roleId) or "DD",
        positions = positions,
        onLockChanged = function(locked) context.lock(context.index, locked) end,
        onRemove = function() context.clear(context.index) end,
        onAssign = function(i) context.assign(i, context.name) end,
        onReplace = function(name) context.assign(context.index, name) end,
    })
end

function UI:ClearButtons()
    if self.customTitleList then
        self.customTitleList.rebuilding = true
        self.customTitleList:SetRows({}, nil)
    end
    self.lastRenderedRoster = nil
    self.managementPalette = nil

    if self.assignmentRowLabels then
        for _, label in ipairs(self.assignmentRowLabels) do
            local row = label.tpBinding
            if row then
                row.assignment, row.entry = nil, nil
                row.mechanic, row.definition = nil, nil
            end
        end
        ZO_ClearNumericallyIndexedTable(self.assignmentRowLabels)
    end
    self:CancelAssignmentDrag()
    self:HideAssignmentChatAction()
    self:HidePlayerAssignmentDropdown()
    self:HideThemedMenu()
    self:HideTrialDropdown()
    self.buttons = self.buttons or {}
    for _, btn in ipairs(self.buttons) do
        if btn then btn:SetHidden(true) end
    end
    ZO_ClearNumericallyIndexedTable(self.buttons)
end

function UI:ShouldExpandMechanic(mechName, savedZone)

    if self.assignmentsManuallyCollapsed then return false end
    if self.activeTab == "builtIn" and self:GetSelectedCustomMechanicId(self.myAssignmentsTrialKey) then
        return false
    end

    local entries = savedZone and savedZone[mechName]
    local hasConfiguredSlots = type(entries) == "table" and #entries > 0
    return hasConfiguredSlots
        and (TP.lastMechanicShown == nil or TP.lastMechanicShown == mechName)
end

function UI:PopulateMechanicList()
    if not self.window or not self.container then self:Create() end
    local manage = self.activeTab == "custom"

    if manage and self.managementPalette and self.managementPalette == self:GetPalette() then
        self:HideTransientPopups()
        self:ApplyAdaptivePanelWidth()
        self:UpdatePanelMouseInteractionForUIMode()
        if TP.UpdateGroupEventSubscriptions then TP.UpdateGroupEventSubscriptions() end
        return
    end
    local key, scroll
    if not manage then
        -- Group listeners are deliberately inactive during closed or unselected views.
        -- Refresh on demand before rendering any saved rows in those views.
        if TP.GroupRuntime and not TP.GroupRuntime.IsActive() then TP.InvalidateGroupSnapshot() end
        key = self.myAssignmentsTrialKey
        if key ~= TP.NON_TRIALS_KEY then
            key = TP.GetCustomTrialKeyForZone(self:GetSelectedZoneId())
        end
        if not key or not TP.GetCustomTrialName(key) then
            key = TP.GetCustomTrialKeyForZone(TP.GetAlphabeticalFirstTrialZoneId())
        end
        self.myAssignmentsTrialKey = key
        if TP.SV then TP.SV.myAssignmentsTrialKey = key end
        scroll = self:BeginMyAssignmentsRefresh(key)
    end
    self:ClearButtons()
    self:BeginListControlReuse()
    self:BeginAdaptiveWidthLayout()
    self:UpdateCustomTabAppearance()
    if manage then
        self:BuildManagementRows()
        self.managementPalette = self:GetPalette()
    else
        self:BuildTrialRows()
    end
    self:ApplyAdaptivePanelWidth()
    self:ApplyOpacity()
    if not manage then self:EndMyAssignmentsRefresh(scroll) end
    if self.customTitleList then
        self.customTitleList.rebuilding = false
        self.customTitleList:RefreshVisible()
    end
    self:UpdatePanelMouseInteractionForUIMode()
    if TP.UpdateGroupEventSubscriptions then TP.UpdateGroupEventSubscriptions() end
end

local function onSelectorMouseEnter(control)
    local row = control.tpBinding
    local p, trialLabel = row.p, row.trialLabel
    trialLabel:SetColor(unpack(p.hoverText))
end

local function onSelectorMouseExit(control)
    local row = control.tpBinding
    local p, trialLabel = row.p, row.trialLabel
    trialLabel:SetColor(unpack(p.zoneText))
end

local function onSelectorMouseUp(control, mouseButton, upInside)
    local row = control.tpBinding
    local self, trialSelector = row.self, row.trialSelector
    if not upInside or mouseButton ~= MOUSE_BUTTON_INDEX_LEFT then return end
    self:ShowTrialDropdown(trialSelector)
end

-- Read live bindings rather than closing over pooled controls or stale player names.
local function activeSlot(control)
    local row = control.tpBinding
    if row and (row.entry or row.assignment) then return row end
end

local function onSlotMouseDown(control, button)
    local row = activeSlot(control)
    if not row or row.readOnly or button ~= MOUSE_BUTTON_INDEX_LEFT then return end
    local name = row.playerName or row.assignedName
    if name and name ~= "@Missing" then
        UI:BeginAssignmentDrag(control, row.dragContextKey, row.kind,
            row.currentZoneId, row.mechName, row.trialKey, row.mechanicId,
            row.positionNumber or row.slotIndex, name)
    end
end

local function onSlotMouseUp(control, button, upInside)
    local row = activeSlot(control)
    if not row or row.readOnly then return end
    if UI:FinishAssignmentDrag(control, button) or not upInside then return end
    local context = getSlotContext(row)
    if not context then return end
    if context.name == "@Missing" then
        if button ~= MOUSE_BUTTON_INDEX_LEFT and button ~= MOUSE_BUTTON_INDEX_RIGHT then return end
        local required = context.roleAt(context.index)
        local requiredLabel = TP.GetRoleLabelForRoleId(required) or "DD"
        local entries = {}
        for _, candidate in ipairs(TP.GetManualAssignmentCandidates()) do
            local name = candidate.name
            local label, tone = UI:FormatManualAssignmentCandidate(candidate, required, requiredLabel)
            entries[#entries + 1] = {
                label = label, tone = tone,
                callback = function() context.assign(context.index, name) end,
            }
        end
        UI:ShowPlayerAssignmentDropdown(control, nil, entries)
    elseif button == MOUSE_BUTTON_INDEX_RIGHT then
        showSlotContextMenu(control, context)
    elseif button == MOUSE_BUTTON_INDEX_LEFT and context.name ~= TP.NormalizeName(GetUnitDisplayName("player")) then
        if TP.GetUnitTagByName(context.name) then
            TP.StartWhisperAssignment(context.name, context.position)
        else
            TP.NotifyWarning("TP-GROUP-002")
        end
    end
end

local function onSlotMouseEnter(control)
    local row = activeSlot(control)
    if not row then return end
    local palette = row.p or row.palette
    local isDropTarget = not row.readOnly and UI:TrackAssignmentDragTarget(control, row.dragContextKey,
        row.positionNumber or row.slotIndex, palette, row.baseColor)
    if not isDropTarget then control:SetColor(unpack(palette.hoverText)) end
end

local function onSlotMouseExit(control)
    local row = activeSlot(control)
    if not row then return end
    if not row.readOnly then UI:ClearAssignmentDragTarget(control, row.baseColor) end
    control:SetColor(unpack(row.baseColor))
end

function UI:BindAssignmentSlot(control, kind)
    local binding = control.tpBinding
    if not binding then
        binding = {}
        control.tpBinding = binding
        control:SetHandler("OnMouseDown", onSlotMouseDown)
        control:SetHandler("OnMouseUp", onSlotMouseUp)
        control:SetHandler("OnMouseEnter", onSlotMouseEnter)
        control:SetHandler("OnMouseExit", onSlotMouseExit)
    end
    binding.kind = kind
    return binding
end

function UI:CreateAssignmentSlotLabel(parent, pool, key, anchorKey, y, inset, height,
    font, entry, name, position, requiredRole, palette, compact, fixedWidth)
    local label = (pool or self):AcquireListControl(parent, CT_LABEL, key)
    label.tpScrollAnchorKey, label.tpScrollAnchorY, label.tpScrollAnchorHeight = anchorKey, y, height
    label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    label:SetAnchor(TOPLEFT, parent, TOPLEFT, inset, y)
    local width, color = self:UpdateAssignmentLabel(label, entry, name, position,
        requiredRole, palette, font, height, compact, true)
    if fixedWidth then label:SetDimensions(math.min(width, fixedWidth), height)
    else self:RegisterAdaptiveAssignmentLabel(label, width, height) end
    label:SetMouseEnabled(true)
    return label, color
end

local function styleAssignmentTitle(button, palette, active, hovered)
    button.activeMark:SetHidden(not active)
    button.rowBg:SetCenterColor(unpack(hovered and palette.hoverRow or (active and palette.activeRow or palette.row)))
    button.rowBg:SetEdgeColor(unpack(hovered and palette.hoverEdge or (active and palette.activeEdge or palette.rowEdge)))
    button.label:SetColor(unpack(hovered and palette.hoverText or (active and palette.activeText or palette.text)))
end

local function onTitleEnter(control)
    local binding = control.tpBinding
    styleAssignmentTitle(control, binding.titlePalette, binding.titleActive, true)
end

local function onTitleExit(control)
    local binding = control.tpBinding
    styleAssignmentTitle(control, binding.titlePalette, binding.titleActive, false)
end

function UI:CreateAssignmentTitleRow(pool, key, anchorKey, y, title, active, palette, onClick)
    local button = (pool or self):AcquireListControl(self.container, CT_BUTTON, key)
    button.tpLayoutHeight, button.tpPanelWidthMode = 31, "full"
    button.tpScrollAnchorKey, button.tpScrollAnchorY, button.tpScrollAnchorHeight = anchorKey, y, 31
    button:SetAnchor(TOPLEFT, self.container, TOPLEFT, 0, y)
    button:SetMouseEnabled(true)
    if button.SetClickSound then button:SetClickSound("Click") end
    if not button.rowBg then
        button.rowBg = WINDOW_MANAGER:CreateControl(nil, button, CT_BACKDROP)
        button.rowBg:SetAnchorFill(button)
    end
    button.rowBg:SetEdgeTexture(nil, 1, 1, 1)
    button.rowBg:SetDrawLevel(1)
    if not button.activeMark then
        button.activeMark = WINDOW_MANAGER:CreateControl(nil, button, CT_BACKDROP)
        button.activeMark:SetDimensions(3, 20)
        button.activeMark:SetAnchor(LEFT, button, LEFT, 1, 0)
    end
    button.activeMark:SetCenterColor(unpack(palette.activeMark))
    button.activeMark:SetEdgeColor(unpack(palette.activeMark))
    button.activeMark:SetDrawLevel(2)
    if not button.label then button.label = WINDOW_MANAGER:CreateControl(nil, button, CT_LABEL) end
    local label = button.label
    label:ClearAnchors()
    label:SetAnchor(TOPLEFT, button, TOPLEFT, 12, 0)
    label:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, active and self:AssignmentTitleRightInset() or -6, 0)
    TP.SetListFont(label, getThemedFont("BOLD_FONT", 15))
    if label.SetWrapMode and TEXT_WRAP_MODE_ELLIPSIS then label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS) end
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    label:SetDrawLevel(3)
    label:SetText("•  " .. title)
    styleAssignmentTitle(button, palette, active, false)
    local binding = button.tpBinding
    if not binding then
        binding = {}
        button.tpBinding = binding
        button:SetHandler("OnMouseEnter", onTitleEnter)
        button:SetHandler("OnMouseExit", onTitleExit)
        button:SetHandler("OnMouseUp", onClick)
    end
    binding.titlePalette, binding.titleActive = palette, active
    return button, binding
end

local function onMechanicMouseUp(control, button, upInside)
    local row = control.tpBinding
    local self, currentZoneId = row.self, row.currentZoneId
    if not upInside or button ~= MOUSE_BUTTON_INDEX_LEFT then return end
    local selectedMechanic = control.mechName
    if not selectedMechanic then return end

    if TP.lastMechanicShown == selectedMechanic then

        self.assignmentsManuallyCollapsed = true
        TP.lastMechanicShown = nil
        TP.InvalidateGroupSnapshot()
        self:PopulateMechanicList()
        return
    end

    self.assignmentsManuallyCollapsed = false
    TP.AssignSpecificMechanic(currentZoneId, selectedMechanic, self:ShowsSendButton())
end

local function onClearMouseEnter(control)
    local row = control.tpBinding
    local p, clearAssignmentsLabel = row.p, row.clearAssignmentsLabel
    clearAssignmentsLabel:SetColor(unpack(p.clearHoverText))
end

local function onClearMouseExit(control)
    local row = control.tpBinding
    local p, clearAssignmentsLabel = row.p, row.clearAssignmentsLabel
    clearAssignmentsLabel:SetColor(unpack(p.clearText))
end

local function onClearMouseDown(control)
    local row = control.tpBinding
    local p, clearAssignmentsLabel = row.p, row.clearAssignmentsLabel
    clearAssignmentsLabel:SetColor(unpack(p.clearPressedText))
end

local function onClearMouseUp(control)
    local row = control.tpBinding
    local p, clearAssignmentsLabel = row.p, row.clearAssignmentsLabel
    clearAssignmentsLabel:SetColor(unpack(p.clearHoverText))
end

local function onClearClicked(control)
    local row = control.tpBinding
    local self = row.self
    PlaySound(SOUNDS.DIALOG_ACCEPT)

    TP.ClearAllPlayerAssignments()
    self.assignmentsManuallyCollapsed = false
    self.customLastMechanicId = nil
    self.nonTrialsLastMechanicId = nil

    TP.UI:PopulateMechanicList()
    TP.ClearChatEntry()
end

function UI:BuildTrialRows()
    local currentZoneId = self:GetSelectedZoneId()
    local isNonTrialsSelected = TP.NON_TRIALS_KEY ~= nil
        and self.myAssignmentsTrialKey == TP.NON_TRIALS_KEY
    local trialData = isNonTrialsSelected and true or TP.GetTrialData(currentZoneId)
    if not trialData then
        self:UpdatePanelMouseInteractionForUIMode()
        return
    end
    local zoneName = isNonTrialsSelected and (TP.NON_TRIALS_LABEL or "Non-Trials")
        or TP.GetTrialDisplayName(currentZoneId)
    local wm = WINDOW_MANAGER
    local p = self:GetPalette()
    local offsetY = 10
    local items = self:AssignmentList(self.myAssignmentsTrialKey)
    local clearInHeading = items[1] and items[1].heading ~= nil

    local clearAssignmentsButton = self:AcquireListControl(self.container, CT_BUTTON, "builtInClearButton")
    clearAssignmentsButton:SetDimensions(66, 22)
    clearAssignmentsButton:SetAnchor(TOPRIGHT, self.container, TOPRIGHT, -4, offsetY + 3)
    clearAssignmentsButton:SetClickSound("Click")

    local clearAssignmentsLabel = clearAssignmentsButton.tpClearLabel
    if not clearAssignmentsLabel then
        clearAssignmentsLabel = wm:CreateControl(nil, clearAssignmentsButton, CT_LABEL)
        clearAssignmentsButton.tpClearLabel = clearAssignmentsLabel
    end
    TP.SetListFont(clearAssignmentsLabel, getThemedFont("MEDIUM_FONT", 12))
    clearAssignmentsLabel:SetText("clear all")
    clearAssignmentsLabel:SetColor(unpack(p.clearText))
    clearAssignmentsLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    if clearAssignmentsLabel.ClearAnchors then clearAssignmentsLabel:ClearAnchors() end
    clearAssignmentsLabel:SetAnchorFill(clearAssignmentsButton)

    clearAssignmentsButton:SetEnabled(true)
    clearAssignmentsButton:SetMouseEnabled(true)
    clearAssignmentsButton:SetAlpha(1)
    clearAssignmentsButton.tpDisabled = false
    local binding = clearAssignmentsButton.tpBinding
    if not binding then
        binding = {}
        clearAssignmentsButton.tpBinding = binding
        clearAssignmentsButton:SetHandler("OnMouseEnter", onClearMouseEnter)
        clearAssignmentsButton:SetHandler("OnMouseExit", onClearMouseExit)
        clearAssignmentsButton:SetHandler("OnMouseDown", onClearMouseDown)
        clearAssignmentsButton:SetHandler("OnMouseUp", onClearMouseUp)
        clearAssignmentsButton:SetHandler("OnClicked", onClearClicked)
    end
    binding.p = p
    binding.clearAssignmentsLabel = clearAssignmentsLabel
    binding.self = self

    table.insert(self.buttons, clearAssignmentsButton)
    if not clearInHeading then offsetY = offsetY + 24 end

    local savedZone = not isNonTrialsSelected
        and ((TP.savedAssignments and TP.savedAssignments[currentZoneId]) or {}) or {}

    local function drawBuiltin(mechName, offsetY)
        local mechanicDefinition = TP.GetMechanicDefinition(currentZoneId, mechName)
        local mechanicDisplayName = mechanicDefinition and mechanicDefinition.displayName or mechName
        local isActive = TP.lastMechanicShown == mechName
        local btn, binding = self:CreateAssignmentTitleRow(nil, "builtInMechanicRow",
            "builtin-row:" .. tostring(currentZoneId) .. ":" .. tostring(mechName),
            offsetY, mechanicDisplayName, isActive, p, onMechanicMouseUp)
        btn.mechName = mechName
        if isActive then
            self:ShowAssignmentShuffleAction(btn, function(mouseButton)

                local shuffled = TP.SmartShuffleMechanic(
                    currentZoneId, mechName, mouseButton ~= MOUSE_BUTTON_INDEX_RIGHT)
                if shuffled and not self:ShowsSendButton() then
                    TP.PrintCurrentAssignments(currentZoneId, mechName)
                end
            end, p)
            self:ShowAssignmentChatAction(btn, function()
                TP.PrintCurrentAssignments(currentZoneId, mechName)
            end, p)
        end

        binding.p = p
        binding.self = self
        binding.currentZoneId = currentZoneId

        table.insert(self.buttons, btn)

        offsetY = offsetY + 38

        local mechanicEntries = savedZone[mechName]
        if self:ShouldExpandMechanic(mechName, savedZone) then
            for i, entry in ipairs(mechanicEntries or {}) do
                local playerName = entry.name
                local pos = entry.position
                local positionNumber = i
                local positionName = pos

                local requiredRole = TP.GetRequiredRoleForPosition(currentZoneId, mechName, i)
                local requiredRoleLabel = requiredRole and TP.GetRoleLabelForRoleId(requiredRole) or "DD"
                local playerLabel, baseColor = self:CreateAssignmentSlotLabel(self.container, nil,
                    "builtInAssignmentLabel", "builtin-position:" .. tostring(currentZoneId) .. ":" .. tostring(mechName) .. ":" .. i,
                    offsetY, 25, 23, getThemedFont("MEDIUM_FONT", 14),
                    entry, playerName, pos, requiredRoleLabel, p, true)
                local dragContextKey = "builtin:" .. tostring(currentZoneId) .. ":" .. tostring(mechName)
                local binding = self:BindAssignmentSlot(playerLabel, "builtin")
                binding.self = self
                binding.dragContextKey = dragContextKey
                binding.currentZoneId = currentZoneId
                binding.mechName = mechName
                binding.positionNumber = positionNumber
                binding.playerName = playerName
                binding.entry = entry
                binding.positionName = positionName
                binding.p = p
                binding.baseColor = baseColor

                table.insert(self.buttons, playerLabel)
                offsetY = offsetY + 23
            end
            offsetY = offsetY + 5

        end

        return offsetY
    end

    offsetY = self:AppendCustomRows(self.myAssignmentsTrialKey, offsetY,
        isNonTrialsSelected, isNonTrialsSelected, drawBuiltin, items, clearInHeading)

    local sepBottom = self:AcquireListControl(self.window, CT_TEXTURE, "builtInFooterDivider")
    sepBottom:SetColor(unpack(p.zoneText))
    sepBottom:SetDrawLevel(2)
    sepBottom:SetMouseEnabled(false)
    sepBottom:SetAnchor(BOTTOM, self.window, BOTTOM, 0, -31)
    self.footerDivider = sepBottom
    table.insert(self.buttons, sepBottom)

    local trialSelector = self:AcquireListControl(self.window, CT_BUTTON, "builtInTrialSelector")
    trialSelector:SetAnchor(BOTTOM, self.window, BOTTOM, 0, -5)
    self.trialSelector = trialSelector
    trialSelector:SetDrawLevel(1)
    trialSelector:SetMouseEnabled(true)
    trialSelector:SetClickSound("Click")

    local trialLabel = trialSelector.tpTrialLabel
    if not trialLabel then
        trialLabel = wm:CreateControl(nil, trialSelector, CT_LABEL)
        trialSelector.tpTrialLabel = trialLabel
    end

    if trialLabel.ClearAnchors then trialLabel:ClearAnchors() end
    TP.SetListFont(trialLabel, getThemedFont("BOLD_FONT", 14))

    trialLabel:SetText(zoneName .. "   v")
    trialLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    trialLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    trialLabel:SetAnchorFill(trialSelector)
    trialLabel:SetColor(unpack(p.zoneText))
    trialLabel:SetDrawLevel(3)

    self.trialSelector = trialSelector
    self.trialLabel = trialLabel
    self.trialArrow = nil

    local binding = trialSelector.tpBinding
    if not binding then
        binding = {}
        trialSelector.tpBinding = binding
        trialSelector:SetHandler("OnMouseEnter", onSelectorMouseEnter)
        trialSelector:SetHandler("OnMouseExit", onSelectorMouseExit)
        trialSelector:SetHandler("OnMouseUp", onSelectorMouseUp)
    end
    binding.p = p
    binding.trialLabel = trialLabel
    binding.self = self
    binding.trialSelector = trialSelector
    table.insert(self.buttons, trialSelector)

    self.contentHeight = offsetY + 40
end

