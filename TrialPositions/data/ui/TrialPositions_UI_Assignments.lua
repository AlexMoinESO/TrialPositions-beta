-- TrialPositions_UI_Assignments.lua
-- Assignment context menus, row handlers and trial rendering.

local TP = TrialPositions
local UI = TP.UI
local getThemedFont = TP.GetThemedFont

local function getManualAssignmentRoleInfo(zoneId, mechKey, positionIndex)
    local requiredRoleId = TP.GetRequiredRoleForPosition(zoneId, mechKey, positionIndex)
    local requiredRoleLabel = TP.GetRoleLabelForRoleId(requiredRoleId) or "DD"
    return requiredRoleId, requiredRoleLabel
end

local function formatManualAssignmentCandidate(candidate, requiredRoleId, requiredRoleLabel)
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

function UI:FormatManualAssignmentCandidate(candidate, requiredRoleId, requiredRoleLabel)
    return formatManualAssignmentCandidate(candidate, requiredRoleId, requiredRoleLabel)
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
    table.insert(entries, {separator = true})

    table.insert(entries, {label = "Assign " .. playerName .. " to", header = true})
    for _, position in ipairs(positions) do
        local targetIndex = position.index
        if targetIndex ~= context.positionIndex then
            local targetRoleLabel = position.requiredRoleLabel or "DD"
            local targetRoleId = position.requiredRoleId
            local roleMismatch = playerRoleId ~= nil
                and targetRoleId ~= nil and playerRoleId ~= targetRoleId
            local label = string.format("Assign to [%s] [%s slot]", position.name, targetRoleLabel)
            if playerRoleId == nil and targetRoleId ~= nil then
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

    table.insert(entries, {separator = true})
    table.insert(entries, {label = "Replace " .. tostring(positionName) .. " with", header = true})
    for _, candidate in ipairs(candidates) do
        if candidate.name ~= playerName then
            local candidateName = candidate.name
            local candidateLabel, tone = formatManualAssignmentCandidate(
                candidate, currentRequiredRoleId, currentRequiredRoleLabel)
            table.insert(entries, {
                label = candidateLabel,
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

    self:ShowThemedMenu(context.anchorControl or GuiRoot, entries, {width = 320})
    return true
end

local function showPlayerContextMenu(playerName, currentZoneId, mechKey, positionIndex, anchorControl, positionLabel)
    if not playerName then return end

    local strategy = TP.GetMechanicAssignmentStrategy(currentZoneId, mechKey)
    local isKnot = strategy == TP.ASSIGNMENT_STRATEGIES.KNOT
    local isHoF = strategy == TP.ASSIGNMENT_STRATEGIES.HOF_LAST_BOSS
    local mechPositions = TP.GetMechanicPositions(currentZoneId, mechKey) or {}
    local savedEntries = TP.savedAssignments
        and TP.savedAssignments[currentZoneId]
        and TP.savedAssignments[currentZoneId][mechKey]
    local currentEntry = savedEntries and savedEntries[positionIndex]
    local currentRequiredRoleId, currentRequiredRoleLabel = getManualAssignmentRoleInfo(
        currentZoneId, mechKey, positionIndex)
    local positions = {}

    for index, name in ipairs(mechPositions) do
        local requiredRoleId, requiredRoleLabel = getManualAssignmentRoleInfo(
            currentZoneId, mechKey, index)
        local row = savedEntries and savedEntries[index]
        positions[#positions + 1] = {
            index = index,
            name = name,
            requiredRoleId = requiredRoleId,
            requiredRoleLabel = requiredRoleLabel,
            locked = row and row.locked == true or false,
            playerName = row and row.name or nil,
        }
    end

    UI:ShowAssignmentPlayerContextMenu({
        playerName = playerName,
        positionName = positionLabel or mechPositions[positionIndex] or "player",
        positionIndex = positionIndex,
        anchorControl = anchorControl,
        currentLocked = currentEntry and currentEntry.locked == true or false,
        currentRequiredRoleId = currentRequiredRoleId,
        currentRequiredRoleLabel = currentRequiredRoleLabel,
        positions = positions,
        onLockChanged = function(locked)
            if isKnot then
                TP.SetKnotPositionLocked(mechKey, positionIndex, locked)
            elseif isHoF then
                TP.SetHoFPositionLocked(positionIndex, locked)
            else
                TP.SetAssignmentLocked(currentZoneId, mechKey, positionIndex, locked)
            end
        end,
        onRemove = function()
            TP.ClearBuiltInAssignment(currentZoneId, mechKey, positionIndex)
        end,
        onAssign = function(targetIndex)
            if isKnot then
                TP.OverrideKnotAssignment(mechKey, targetIndex, playerName, true)
            elseif isHoF then
                TP.OverrideHoFAssignment(targetIndex, playerName, true)
            else
                TP.OverrideAssignment(currentZoneId, mechKey, targetIndex, playerName, true, true)
            end
        end,
        onReplace = function(candidateName)
            if isKnot then
                TP.OverrideKnotAssignment(mechKey, positionIndex, candidateName, true)
            elseif isHoF then
                TP.OverrideHoFAssignment(positionIndex, candidateName, true)
            else
                TP.OverrideAssignment(currentZoneId, mechKey, positionIndex, candidateName, true, true)
            end
        end,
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
        if key then
            local start_y = self.contentHeight - 40
            local standalone = key == TP.NON_TRIALS_KEY
            local final_y = self:AppendCustomRows(key, start_y, standalone, standalone)
            self.contentHeight = self.contentHeight + math.max(0, final_y - start_y + 10)
        end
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

-- Shared handlers read the current assignment context from the control.
local function onSlotMouseDown(control, button)
    local row = control.tpBinding
    if not row.entry then return end
    local self, dragContextKey, currentZoneId = row.self, row.dragContextKey, row.currentZoneId
    local mechName, positionNumber, playerName = row.mechName, row.positionNumber, row.playerName
    if button == MOUSE_BUTTON_INDEX_LEFT and playerName ~= "@Missing" then
        self:BeginAssignmentDrag(control, dragContextKey, "builtin",
            currentZoneId, mechName, nil, nil, positionNumber,
            playerName)
    end
end

local function onSlotMouseUp(control, button, upInside)
    local row = control.tpBinding
    if not row.entry then return end
    local self, currentZoneId, mechName = row.self, row.currentZoneId, row.mechName
    local positionNumber, playerName, positionName = row.positionNumber, row.playerName, row.positionName
    local myName = row.myName
    if self:FinishAssignmentDrag(control, button) then return end
    if not upInside then return end
    if playerName == "@Missing" then
        if button == MOUSE_BUTTON_INDEX_LEFT or button == MOUSE_BUTTON_INDEX_RIGHT then
            local strategy = TP.GetMechanicAssignmentStrategy(currentZoneId, mechName)
            local isKnotPosition = strategy == TP.ASSIGNMENT_STRATEGIES.KNOT
            local isHoFPosition = strategy == TP.ASSIGNMENT_STRATEGIES.HOF_LAST_BOSS
            local requiredRoleId, requiredRoleLabel = getManualAssignmentRoleInfo(
                currentZoneId, mechName, positionNumber)
            local entries = {}
            for _, candidate in ipairs(TP.GetManualAssignmentCandidates()) do
                local candidateName = candidate.name
                local candidateLabel, tone = formatManualAssignmentCandidate(
                    candidate, requiredRoleId, requiredRoleLabel)
                table.insert(entries, {
                    label = candidateLabel,
                    tone = tone,
                    callback = function()
                        if isKnotPosition then
                            TP.OverrideKnotAssignment(mechName, positionNumber, candidateName, true)
                        elseif isHoFPosition then
                            TP.OverrideHoFAssignment(positionNumber, candidateName, true)
                        else
                            TP.OverrideAssignment(currentZoneId, mechName, positionNumber, candidateName, true, true)
                        end
                    end,
                })
            end
            self:ShowPlayerAssignmentDropdown(control,
                "Assign [" .. requiredRoleLabel .. " slot]", entries)
        end
        return
    end
    if button == MOUSE_BUTTON_INDEX_RIGHT then
        showPlayerContextMenu(playerName, currentZoneId, mechName, positionNumber, control, positionName)
    elseif button == MOUSE_BUTTON_INDEX_LEFT and playerName ~= myName then
        local unitTag = TP.GetUnitTagByName(playerName)
        if unitTag then
            TP.StartWhisperAssignment(playerName, positionName)
        else
            TP.NotifyWarning("TP-GROUP-002")
        end
    end
end

local function onSlotMouseEnter(control)
    local row = control.tpBinding
    if not row.entry then return end
    local self, dragContextKey, positionNumber = row.self, row.dragContextKey, row.positionNumber
    local p, baseColor = row.p, row.baseColor
    local isDropTarget = self:TrackAssignmentDragTarget(control, dragContextKey,
        positionNumber, p, baseColor)
    if not isDropTarget then control:SetColor(unpack(p.hoverText)) end
end

local function onSlotMouseExit(control)
    local row = control.tpBinding
    if not row.entry then return end
    local self, baseColor = row.self, row.baseColor
    self:ClearAssignmentDragTarget(control, baseColor)
    control:SetColor(unpack(baseColor))
end

local function onMechanicMouseEnter(selfBtn)
    local row = selfBtn.tpBinding
    local p = row.p
    selfBtn.label:SetColor(unpack(p.hoverText))
    selfBtn.rowBg:SetCenterColor(unpack(p.hoverRow))
    selfBtn.rowBg:SetEdgeColor(unpack(p.hoverEdge))
end

local function onMechanicMouseExit(selfBtn)
    local row = selfBtn.tpBinding
    local p = row.p
    if TP.lastMechanicShown == selfBtn.mechName then
        selfBtn.label:SetColor(unpack(p.activeText))
        selfBtn.rowBg:SetCenterColor(unpack(p.activeRow))
        selfBtn.rowBg:SetEdgeColor(unpack(p.activeEdge))
    else
        selfBtn.label:SetColor(unpack(p.text))
        selfBtn.rowBg:SetCenterColor(unpack(p.row))
        selfBtn.rowBg:SetEdgeColor(unpack(p.rowEdge))
    end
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
    local offsetY = 0

    offsetY = offsetY + 10

    local vetLabel = self:AcquireListControl(self.container, CT_LABEL, "builtInSectionHeading")
    TP.SetListFont(vetLabel, getThemedFont("MEDIUM_FONT", 14))
    vetLabel:SetText("ASSIGNMENTS")
    vetLabel:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    vetLabel:SetAnchor(TOPLEFT, self.container, TOPLEFT, 0, offsetY)
    vetLabel:SetColor(unpack(p.section))
    table.insert(self.buttons, vetLabel)
    offsetY = offsetY + 21

    local clearAssignmentsButton = self:AcquireListControl(self.container, CT_BUTTON, "builtInClearButton")
    clearAssignmentsButton:SetDimensions(66, 22)
    clearAssignmentsButton:SetAnchor(TOPRIGHT, self.container, TOPRIGHT, -4, offsetY - 18)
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

    local mechOrder = isNonTrialsSelected and {} or (TP.GetMechanicOrder(currentZoneId) or {})
    local savedZone = not isNonTrialsSelected
        and ((TP.savedAssignments and TP.savedAssignments[currentZoneId]) or {}) or {}

    for index, mechName in ipairs(mechOrder) do
        local mechanicDefinition = TP.GetMechanicDefinition(currentZoneId, mechName)
        local mechanicDisplayName = mechanicDefinition and mechanicDefinition.displayName or mechName
        local btn = self:AcquireListControl(self.container, CT_BUTTON, "builtInMechanicRow")
        btn.tpLayoutHeight = 31
        btn.tpPanelWidthMode = "full"
        btn:SetAnchor(TOPLEFT, self.container, TOPLEFT, 0, offsetY)
        btn.mechName = mechName
        btn.tpScrollAnchorKey = "builtin-row:" .. tostring(currentZoneId) .. ":" .. tostring(mechName)
        btn.tpScrollAnchorY = offsetY
        btn.tpScrollAnchorHeight = 31
        btn:SetMouseEnabled(true)
        btn:SetClickSound("Click")

        local rowBg = btn.rowBg
        if not rowBg then
            rowBg = wm:CreateControl(nil, btn, CT_BACKDROP)
            rowBg:SetAnchorFill(btn)
            btn.rowBg = rowBg
        end
        rowBg:SetCenterColor(unpack(p.row))
        rowBg:SetEdgeColor(unpack(p.rowEdge))
        rowBg:SetEdgeTexture(nil, 1, 1, 1)
        rowBg:SetDrawLevel(1)
        local activeMark = btn.activeMark
        if not activeMark then
            activeMark = wm:CreateControl(nil, btn, CT_BACKDROP)
            btn.activeMark = activeMark
            activeMark:SetDimensions(3, 20)
            activeMark:SetAnchor(LEFT, btn, LEFT, 1, 0)
        end
        activeMark:SetCenterColor(unpack(p.activeMark))
        activeMark:SetEdgeColor(unpack(p.activeMark))
        activeMark:SetDrawLevel(2)

        local label = btn.label
        if not label then
            label = wm:CreateControl(nil, btn, CT_LABEL)
            btn.label = label
        end
        local isActive = TP.lastMechanicShown == mechName
        TP.SetListFont(label, getThemedFont("BOLD_FONT", 15))
        if label.ClearAnchors then label:ClearAnchors() end
        label:SetAnchor(TOPLEFT, btn, TOPLEFT, 12, 0)
        label:SetAnchor(BOTTOMRIGHT, btn, BOTTOMRIGHT, isActive and self:AssignmentTitleRightInset() or -6, 0)
        if label.SetWrapMode and TEXT_WRAP_MODE_ELLIPSIS then
            label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        end
        label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        label:SetDrawLevel(3)
        label:SetText("•  " .. mechanicDisplayName)

        activeMark:SetHidden(not isActive)
        if isActive then
            label:SetColor(unpack(p.activeText))
            rowBg:SetCenterColor(unpack(p.activeRow))
            rowBg:SetEdgeColor(unpack(p.activeEdge))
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
        else
            label:SetColor(unpack(p.text))
        end

        local binding = btn.tpBinding
        if not binding then
            binding = {}
            btn.tpBinding = binding
            btn:SetHandler("OnMouseEnter", onMechanicMouseEnter)
            btn:SetHandler("OnMouseExit", onMechanicMouseExit)
            btn:SetHandler("OnMouseUp", onMechanicMouseUp)
        end
        binding.p = p
        binding.self = self
        binding.currentZoneId = currentZoneId

        table.insert(self.buttons, btn)

        offsetY = offsetY + 38

        local mechanicEntries = savedZone[mechName]
        if self:ShouldExpandMechanic(mechName, savedZone) then
            local myName = zo_strformat("<<1>>", GetUnitDisplayName("player"))
            for i, entry in ipairs(mechanicEntries or {}) do
                local playerName = entry.name
                local pos = entry.position
                local positionNumber = i
                local positionName = pos

                local requiredRole = TP.GetRequiredRoleForPosition(currentZoneId, mechName, i)
                local requiredRoleLabel = requiredRole and TP.GetRoleLabelForRoleId(requiredRole) or "DD"
                local playerLabel = self:AcquireListControl(self.container, CT_LABEL, "builtInAssignmentLabel")
                playerLabel.tpScrollAnchorKey = "builtin-position:" .. tostring(currentZoneId)
                    .. ":" .. tostring(mechName) .. ":" .. tostring(positionNumber)
                playerLabel.tpScrollAnchorY = offsetY
                playerLabel.tpScrollAnchorHeight = 23
                local assignmentRowHeight = 23
                local font = getThemedFont("MEDIUM_FONT", 14)
                playerLabel:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
                playerLabel:SetAnchor(TOPLEFT, self.container, TOPLEFT, 25, offsetY)

                local desiredWidth, baseColor = self:UpdateAssignmentLabel(playerLabel, entry,
                    playerName, pos, requiredRoleLabel, p, font, assignmentRowHeight, true, true)
                self:RegisterAdaptiveAssignmentLabel(playerLabel, desiredWidth, assignmentRowHeight)

                playerLabel:SetMouseEnabled(true)
                local dragContextKey = "builtin:" .. tostring(currentZoneId) .. ":" .. tostring(mechName)
                local binding = playerLabel.tpBinding
                if not binding then
                    binding = {}
                    playerLabel.tpBinding = binding
                    playerLabel:SetHandler("OnMouseDown", onSlotMouseDown)
                    playerLabel:SetHandler("OnMouseUp", onSlotMouseUp)
                    playerLabel:SetHandler("OnMouseEnter", onSlotMouseEnter)
                    playerLabel:SetHandler("OnMouseExit", onSlotMouseExit)
                end
                binding.self = self
                binding.dragContextKey = dragContextKey
                binding.currentZoneId = currentZoneId
                binding.mechName = mechName
                binding.positionNumber = positionNumber
                binding.playerName = playerName
                binding.entry = entry
                binding.positionName = positionName
                binding.myName = myName
                binding.p = p
                binding.baseColor = baseColor

                table.insert(self.buttons, playerLabel)
                offsetY = offsetY + 23
            end
            offsetY = offsetY + 5

        end

    end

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

