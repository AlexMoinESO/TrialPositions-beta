-- TrialPositions_Custom_Manager.lua
-- Custom assignment organizer, export picker, bin and initialization.

local TP = TrialPositions
local Model, Dialogs, View = TP.Custom.Model, TP.Custom.Dialogs, TP.Custom.View
local normalizeRequiredRole = Model.normalizeRequiredRole
local copyTable = Model.copyTable
local ensureTables = Model.ensureTables
local splitTrialKey = Model.splitTrialKey
local findMechanic = Model.findMechanic
local migrateLegacyCustomTrials = Model.migrateLegacyCustomTrials
local formatCount = Dialogs.formatCount
local formatTransferNumber = Dialogs.formatTransferNumber
local createLabel = Dialogs.createLabel
local showChildWindow = Dialogs.showChildWindow
local hideChildWindow = Dialogs.hideChildWindow
local setCustomButtonEnabled = Dialogs.setCustomButtonEnabled
local createButton = Dialogs.createButton
local createSelectionToolbarButtons = Dialogs.createSelectionToolbarButtons
local applySavedWindowOpacity = Dialogs.applySavedWindowOpacity
local prepareStandardChildWindow = Dialogs.prepareStandardChildWindow
local ensureDialogScrollContainer = Dialogs.ensureDialogScrollContainer
local getAssignmentTrialOptions = Dialogs.getAssignmentTrialOptions
local hideAssignmentTrialMenu = Dialogs.hideAssignmentTrialMenu
local openMechanicEditor = Dialogs.openMechanicEditor
local openTransferWindow = Dialogs.openTransferWindow
local CHILD_WINDOW_MARGIN = Dialogs.CHILD_WINDOW_MARGIN
local CHILD_WINDOW_CONTENT_WIDTH = Dialogs.CHILD_WINDOW_CONTENT_WIDTH
local CHILD_WINDOW_LIST_TOP = Dialogs.CHILD_WINDOW_LIST_TOP
local CHILD_WINDOW_FOOTER_Y = Dialogs.CHILD_WINDOW_FOOTER_Y
local CHILD_WINDOW_FOOTER_HEIGHT = Dialogs.CHILD_WINDOW_FOOTER_HEIGHT
local CHILD_WINDOW_LIST_HEIGHT = Dialogs.CHILD_WINDOW_LIST_HEIGHT
local CREATE_PANEL_LAYOUT = Dialogs.CREATE_PANEL_LAYOUT
local createRow = View.createRow
local addAssignmentTabs = View.addAssignmentTabs
local getSelectedCustomMechanicId = View.getSelectedCustomMechanicId
local createCustomAssignmentPositionLabel = View.createCustomAssignmentPositionLabel
local appendCustomAssignmentsSection = View.appendCustomAssignmentsSection
local NON_TRIALS_KEY = TP.NON_TRIALS_KEY
local MISSING = "@Missing"
local customPlainFont = TP.GetPlainThemedFont

-- Export and Organize use the same selection-entry representation.
local function addCustomEntry(entries, option, group, item)
    local mechanic = item.custom
    if mechanic and mechanic.id then
        entries[#entries + 1] = {
            trialKey = option.key,
            trialName = option.label,
            heading = group.name,
            mechanic = mechanic,
            selectionKey = option.key .. "\31" .. tostring(mechanic.id),
        }
    end
end

local function getExportableAssignments()
    local entries = {}
    for _, option in ipairs(getAssignmentTrialOptions()) do
        for _, group in ipairs(TP.UI:OrganizerGroups(option.key)) do
            for _, item in ipairs(group) do
                addCustomEntry(entries, option, group, item)
            end
        end
    end
    return entries
end

local function describeBinAssignmentPreview(rows, entry, entryKey, startY, palette)
    local y = startY
    local safeEntry = type(entry) == "table" and entry or {}
    local mechanic = type(safeEntry.mechanic) == "table" and copyTable(safeEntry.mechanic) or nil
    if mechanic then
        if type(mechanic.positions) ~= "table" then mechanic.positions = {} end
        for index, position in ipairs(mechanic.positions) do
            if type(position) ~= "table" then
                local positionName = type(position) == "string" and position or ("Position " .. tostring(index))
                mechanic.positions[index] = {name = positionName, role = "any"}
            else
                position.name = type(position.name) == "string" and position.name or ("Position " .. tostring(index))
                position.role = normalizeRequiredRole(position.role)
            end
        end
    end
    local positions = mechanic and mechanic.positions or {}
    local savedAssignments = type(safeEntry.assignments) == "table" and safeEntry.assignments or {}
    if not mechanic or #positions == 0 then
        TP.VirtualList.AddRow(rows, {kind = "label", text = "No saved position details are available.",
            x = 48, width = 520, color = palette.section, poolKey = "binPreviewEmpty"},
            entryKey .. ":preview-empty", y, 18)
        return y + 22
    end

    for slotIndex, _ in ipairs(positions) do
        local saved = savedAssignments[slotIndex]

        local previewAssignment = type(saved) == "table" and copyTable(saved) or {name = MISSING}
        TP.VirtualList.AddRow(rows, {kind = "position", trialKey = safeEntry.trialKey,
            mechanic = mechanic, slot = slotIndex, assignment = previewAssignment},
            entryKey .. ":position:" .. tostring(slotIndex), y, 18)
        y = y + 19
    end
    return y + 3
end

local function bindListLabel(window, item, pool)
    createLabel(window.scrollChild, item.text, item.x, item.tpScrollAnchorY, item.width,
        item.tpScrollAnchorHeight, item.font or "ZoFontGameSmall", item.color, nil, pool, item.poolKey)
end

local function createCompactListButton(parent, text, x, y, width, height, callback, pool, poolKey, palette)
    local button = createButton(parent, text, x, y, width, height, callback, pool, poolKey)
    button:SetDrawLevel(2)
    button.tpQuiet = true
    setCustomButtonEnabled(button, true, palette)
    return button
end

local function createListSurface(parent, pool, poolKey, x, y, width, height, fill, edge)
    local bg = pool:AcquireListControl(parent, CT_BACKDROP, poolKey)
    bg:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    bg:SetDimensions(width, height)
    bg:SetDrawLevel(0)
    bg:SetEdgeTexture(nil, 1, 1, 1)
    bg:SetCenterColor(unpack(fill))
    bg:SetEdgeColor(unpack(edge))
    bg:SetAlpha(1)
    bg:SetMouseEnabled(false)
    return bg
end

local function bindTrialListHeading(parent, item, pool, palette, key)
    local y = item.tpScrollAnchorY
    createListSurface(parent, pool, key .. "Surface", 0, y, CHILD_WINDOW_CONTENT_WIDTH - 8,
        30, palette.header, palette.headerEdge)
    local label = createLabel(parent, item.text, 10, y, CHILD_WINDOW_CONTENT_WIDTH - 28, 30,
        "ZoFontWinH4", palette.title, nil, pool, key)
    label:SetDrawLevel(1)
end

local function refreshCheckboxes(window, changedKey)
    local function refresh(key, button)
        if not button or not button.label then return end
        TP.UI:UpdateDialogCheckbox(button, window.selected[key] == true)
    end
    if changedKey then
        refresh(changedKey, window.checkboxControls and window.checkboxControls[changedKey])
        return
    end
    for key, button in pairs(window.checkboxControls or {}) do refresh(key, button) end
end

local function selectionKey(entry) return entry.selectionKey end

local function capture_list(window)
    local anchors = window.virtualList and window.virtualList.rows or window.rowControls
    return TP.UI:CaptureSemanticScrollState(window.scrollArea, anchors)
end

-- Both export entry points use the same result and explicit size-fallback flow.
local function showAssignmentExport(code, reason, legacy, trialKey, returnWindow)
    if not code and not legacy then
        TP.NotifyTransferIssue(reason or "EXPORT_INTERNAL")
        return false
    end
    openTransferWindow("export", code or legacy, trialKey, false, returnWindow, not code)
    return true
end

local function singleExportMenuEntry(trialKey, mechanicId, returnWindow)
    return {label = "Export this assignment", callback = function()
        local code, reason, legacy = TP.ExportCustomMechanics(trialKey, mechanicId)
        showAssignmentExport(code, reason, legacy, trialKey, returnWindow)
    end}
end

local function showExportTrialMenu(anchor)
    local existingPicker = TP.CustomExportPicker
    if existingPicker and not existingPicker:IsHidden() and existingPicker.sourceAnchor == anchor then
        hideChildWindow(existingPicker)
        return
    end

    local entries = getExportableAssignments()

    local picker = TP.CustomExportPicker
    if not picker then
        picker = TP.UI:CreateChildWindow("TrialPositionsCustomExportPicker")
        TP.CustomExportPicker = picker
        if TP.UI and TP.UI.RegisterScalableMenu then TP.UI:RegisterScalableMenu(picker) end
    end
    picker.sourceAnchor = anchor
    prepareStandardChildWindow(picker, "EXPORT CUSTOM ASSIGNMENTS")
    applySavedWindowOpacity(picker)

    local scrollOk, scrollError = ensureDialogScrollContainer(
        picker, "TrialPositionsCustomExportScrollViewport", CHILD_WINDOW_MARGIN, CHILD_WINDOW_LIST_TOP,
        CHILD_WINDOW_CONTENT_WIDTH, CHILD_WINDOW_LIST_HEIGHT)
    if not scrollOk then
        hideChildWindow(picker)
        TP.NotifyError("TP-CUSTOM-002")
        return
    end

    for _, control in ipairs(picker.controls or {}) do
        if control and control.SetHidden then control:SetHidden(true) end
    end
    picker.controls = {}
    picker.entries = entries

    picker.selected = {}
    picker.expandedEntryKey = nil
    picker.checkboxControls = picker.checkboxControls or {}
    picker.virtualList = picker.virtualList or TP.VirtualList.New(picker, nil, function(row)
        if row.entryKey then picker.checkboxControls[row.entryKey] = nil end
    end)
    TP.UI:BeginListControlReuse()

    local palette = TP.UI:GetPalette()
    local instructionText = #entries > 0
        and "Check to select. Left-click to preview. Right-click to export one assignment."
        or "Create or import a custom assignment first. It will appear here when available."
    local instruction = createLabel(picker, instructionText,
        CHILD_WINDOW_MARGIN, 44, CHILD_WINDOW_CONTENT_WIDTH, 24, "ZoFontGameSmall", palette.text, nil, TP.UI, "exportPickerInstruction")
    table.insert(picker.controls, instruction)

    local selectionLabel = createLabel(picker, "", 18, 70, 350, 20,
        "ZoFontGameSmall", palette.section, nil, TP.UI, "exportPickerSelectionLabel")
    picker.selectionLabel = selectionLabel
    table.insert(picker.controls, selectionLabel)
    local transferLimits = TP.TPA_TRANSFER_LIMITS or {
        maxChars = 28000, estimatedAssignmentsMin = 90, estimatedAssignmentsMax = 150,
    }
    local exportLimitInfo = createLabel(picker,
        "Max. " .. formatTransferNumber(transferLimits.maxChars) .. " characters per export · approx. "
            .. tostring(transferLimits.estimatedAssignmentsMin) .. "–"
            .. tostring(transferLimits.estimatedAssignmentsMax) .. " typical assignments",
        CHILD_WINDOW_MARGIN, 88, CHILD_WINDOW_CONTENT_WIDTH, 16,
        "ZoFontGameSmall", palette.section, nil, TP.UI, "exportPickerLimitInfo")
    table.insert(picker.controls, exportLimitInfo)

    local function updateSelectionUI(changedEntryKey)
        refreshCheckboxes(picker, changedEntryKey)
        local count = TP.CountSelected(picker.entries, picker.selected, selectionKey)
        selectionLabel:SetText(tostring(count) .. " selected  ·  "
            .. tostring(#picker.entries) .. " available")
        if picker.exportSelectedButton then
            setCustomButtonEnabled(picker.exportSelectedButton, count > 0, palette)
        end
        if picker.clearButton then setCustomButtonEnabled(picker.clearButton, count > 0, palette) end
        if picker.selectAllButton then
            setCustomButtonEnabled(picker.selectAllButton, #picker.entries > count, palette)
        end
    end

    local renderRows
    local function bindRow(item, pool)
        local y = item.tpScrollAnchorY
        if item.kind == "label" then
            bindListLabel(picker, item, pool)
            return
        elseif item.kind == "position" then
            createCustomAssignmentPositionLabel(TP.UI, item.entry.trialKey, item.entry.mechanic,
                item.slot, {name = MISSING}, y, palette, false, true, picker.scrollChild,
                "exportPreviewPositionLabel", nil, pool)
            return
        end
        local entry, entryKey = item.entry, item.entryKey
        local expanded = picker.expandedEntryKey == entryKey
        picker.checkboxControls[entryKey] = TP.UI:CreateDialogCheckbox(picker.scrollChild,
            0, y, 28, picker.selected[entryKey], function()
                picker.selected[entryKey] = not picker.selected[entryKey]
                updateSelectionUI(entryKey)
            end, pool, "exportPickerSelectRow", palette)
        createRow(picker.scrollChild, "•  " .. tostring(entry.mechanic.title or "Untitled"),
            y, palette, expanded, 568, function(control, mouseButton)
                if mouseButton == MOUSE_BUTTON_INDEX_RIGHT then
                    TP.UI:ShowThemedMenu(control, {
                        singleExportMenuEntry(entry.trialKey, entry.mechanic.id, picker),
                    }, {parentWindow = picker})
                elseif mouseButton == MOUSE_BUTTON_INDEX_LEFT then
                    local state = capture_list(picker)
                    picker.expandedEntryKey = not expanded and entryKey or nil
                    renderRows(state)
                end
            end, pool, "exportPickerRow", 36)
    end

    renderRows = function(scrollState)
        local rows, trialCounts, y = {}, {}, 0
        local function addLabel(key, text, x, width, height, color, poolKey)
            TP.VirtualList.AddRow(rows, {kind = "label", text = text, x = x,
                width = width, color = color, poolKey = poolKey}, key, y, height)
        end
        if #picker.entries == 0 then
            y = 12
            addLabel("export-empty", "No custom assignments to export yet. Create one or import an assignment first.",
                12, CHILD_WINDOW_CONTENT_WIDTH - 24, 36, palette.text, "exportPickerEmptyState")
            y = 58
        else
            for _, entry in ipairs(picker.entries) do
                trialCounts[entry.trialKey] = (trialCounts[entry.trialKey] or 0) + 1
            end
            local previousTrialKey, previousHeading
            for _, entry in ipairs(picker.entries) do
                local entryKey, trialKey = entry.selectionKey, entry.trialKey
                if trialKey ~= previousTrialKey then
                    if previousTrialKey then y = y + 8 end
                    previousTrialKey, previousHeading = trialKey, nil
                    addLabel("export-trial:" .. tostring(trialKey),
                        tostring(entry.trialName or "Unknown trial") .. "  ·  " .. tostring(trialCounts[trialKey]),
                        2, 600, 20, palette.section, "exportPickerTrialHeading")
                    y = y + 24
                end
                if entry.heading ~= previousHeading then
                    previousHeading = entry.heading
                    addLabel("export-heading:" .. trialKey .. ":" .. entry.heading,
                        entry.heading, 12, 590, 20, palette.zoneText, "exportPickerCategoryHeading")
                    y = y + 24
                end
                TP.VirtualList.AddRow(rows, {kind = "assignment", entry = entry, entryKey = entryKey},
                    "export-check:" .. entryKey, y, 28)
                y = y + 31
                if picker.expandedEntryKey == entryKey then
                    local positions = type(entry.mechanic.positions) == "table" and entry.mechanic.positions or {}
                    if #positions == 0 then
                        addLabel("export:" .. entryKey .. ":preview-empty", "No positions in this assignment.",
                            48, 520, 18, palette.section, "exportPreviewEmpty")
                        y = y + 22
                    else
                        for slot in ipairs(positions) do
                            TP.VirtualList.AddRow(rows, {kind = "position", entry = entry, slot = slot},
                                "export:" .. entryKey .. ":position:" .. tostring(slot), y, 18)
                            y = y + 19
                        end
                        y = y + 3
                    end
                end
                y = y + 3
            end
        end
        picker.virtualList:SetLayout(rows, CHILD_WINDOW_CONTENT_WIDTH,
            math.max(CHILD_WINDOW_LIST_HEIGHT, y + 4), scrollState, bindRow)
        updateSelectionUI()
    end

    local selectAll, clearSelection = createSelectionToolbarButtons(picker, function()
        for _, entry in ipairs(picker.entries) do picker.selected[entry.selectionKey] = true end
        updateSelectionUI()
    end, function()
        picker.selected = {}
        updateSelectionUI()
    end, TP.UI, "exportPickerSelectAllButton", "exportPickerClearButton")
    picker.selectAllButton = selectAll
    picker.clearButton = clearSelection
    local exportSelected = createButton(picker, "Export selected", 426, CHILD_WINDOW_FOOTER_Y, 110, CHILD_WINDOW_FOOTER_HEIGHT, function()
        local selectedItems = {}
        for _, entry in ipairs(picker.entries) do
            if picker.selected[entry.selectionKey] then table.insert(selectedItems, entry) end
        end
        if #selectedItems == 0 then
            TP.NotifyWarning(nil, "Select at least one custom assignment to export.")
            return
        end
        local code, reason, legacy = TP.ExportSelectedCustomMechanics(selectedItems)
        -- Return to the same selection when only the smaller legacy code fits.
        if showAssignmentExport(code, reason, legacy, nil, not code and picker or nil) then
            hideChildWindow(picker)
        end
    end, TP.UI, "exportPickerExportButton")
    picker.exportSelectedButton = exportSelected
    local close = createButton(picker, "Close", 544, CHILD_WINDOW_FOOTER_Y, 78, CHILD_WINDOW_FOOTER_HEIGHT, function()
        hideChildWindow(picker)
    end, TP.UI, "exportPickerCloseButton")

    for _, control in ipairs({instruction, selectionLabel, selectAll, clearSelection,
        exportSelected, close}) do
        table.insert(picker.controls, control)
    end
    picker:SetHandler("OnHide", function() picker.virtualList:ReleaseAll() end)
    picker:SetHandler("OnShow", function() picker.virtualList:RefreshVisible() end)
    renderRows({offset = 0, anchors = {}})
    showChildWindow(picker)
end

local function showCustomAssignmentBin()
    local existingBin = TP.CustomAssignmentBinWindow
    if existingBin and not existingBin:IsHidden() then
        hideChildWindow(existingBin)
        return
    end
    if not ensureTables() then return end

    local bin = TP.CustomAssignmentBinWindow
    if not bin then
        bin = TP.UI:CreateChildWindow("TrialPositionsCustomAssignmentBin")
        TP.CustomAssignmentBinWindow = bin
        if TP.UI and TP.UI.RegisterScalableMenu then TP.UI:RegisterScalableMenu(bin) end
    end

    prepareStandardChildWindow(bin, "DELETED CUSTOM ASSIGNMENTS")
    applySavedWindowOpacity(bin)

    local listTop = CHILD_WINDOW_LIST_TOP + 26
    local listHeight = CHILD_WINDOW_LIST_HEIGHT - 26
    local scrollOk, scrollError = ensureDialogScrollContainer(
        bin, "TrialPositionsCustomBinScrollViewport", CHILD_WINDOW_MARGIN, listTop,
        CHILD_WINDOW_CONTENT_WIDTH, listHeight)
    if not scrollOk then
        hideChildWindow(bin)
        TP.NotifyError("TP-CUSTOM-003")
        return
    end

    for _, control in ipairs(bin.controls or {}) do
        if control and control.SetHidden then control:SetHidden(true) end
    end
    bin.controls = {}
    bin.selected = {}
    bin.expandedEntry = nil
    bin.deleteSelectedArmed = false
    bin.checkboxControls = bin.checkboxControls or {}
    bin.virtualList = bin.virtualList or TP.VirtualList.New(bin, nil, function(row)
        if row.kind == "assignment" then bin.checkboxControls[row.entryRef] = nil end
    end)
    TP.UI:BeginListControlReuse()

    local palette = TP.UI:GetPalette()
    local instruction = createLabel(bin,
        "Click a row to preview · Select entries to restore or permanently delete.",
        CHILD_WINDOW_MARGIN, 40, CHILD_WINDOW_CONTENT_WIDTH, 26, "ZoFontGameSmall", palette.text, nil, TP.UI, "binInstructionLabel")
    table.insert(bin.controls, instruction)

    local status = createLabel(bin, "", 18, 70, 350, 20,
        "ZoFontGameSmall", palette.section, nil, TP.UI, "binStatusLabel")
    bin.statusLabel = status
    table.insert(bin.controls, status)
    local nameColumn = createLabel(bin, "Assignment", 54, 100, 350, 26,
        "ZoFontGameSmall", palette.section, nil, TP.UI, "binNameColumn")
    local categoryColumn = createLabel(bin, "Heading", 442, 100, 168, 26,
        "ZoFontGameSmall", palette.section, TEXT_ALIGN_RIGHT, TP.UI, "binCategoryColumn")
    table.insert(bin.controls, nameColumn)
    table.insert(bin.controls, categoryColumn)

    local function getTrash()
        return TP.SV.customAssignmentTrash or {}
    end

    local function disarmDelete()
        bin.deleteSelectedArmed = false
        if bin.deleteSelectedButton and bin.deleteSelectedButton.label then
            bin.deleteSelectedButton.label:SetText("Delete selected")
        end
    end

    local function updateSelectionUI(changedEntry)
        refreshCheckboxes(bin, changedEntry)
        local trash = getTrash()
        local count = TP.CountSelected(getTrash(), bin.selected)
        status:SetText(tostring(count) .. " selected  ·  " .. tostring(#trash) .. " in Bin")
        if bin.selectAllButton then setCustomButtonEnabled(bin.selectAllButton, #trash > count, palette) end
        if bin.clearButton then setCustomButtonEnabled(bin.clearButton, count > 0, palette) end
        if bin.restoreSelectedButton then setCustomButtonEnabled(bin.restoreSelectedButton, count > 0, palette) end
        if bin.deleteSelectedButton then setCustomButtonEnabled(bin.deleteSelectedButton, count > 0, palette) end
        if not bin.deleteSelectedArmed and bin.deleteSelectedButton and bin.deleteSelectedButton.label then
            bin.deleteSelectedButton.label:SetText("Delete selected")
        end
    end

    local renderRows
    local function bindRow(item, pool)
        local y = item.tpScrollAnchorY
        if item.kind == "heading" then
            bindTrialListHeading(bin.scrollChild, item, pool, palette, "binTrialHeading")
            return
        elseif item.kind == "label" then
            bindListLabel(bin, item, pool)
            return
        elseif item.kind == "position" then
            createCustomAssignmentPositionLabel(TP.UI, item.trialKey, item.mechanic, item.slot,
                item.assignment, y, palette, false, true, bin.scrollChild, "customBinPreviewPositionLabel", nil, pool)
            return
        end
        local entryRef = item.entryRef
        local expanded = bin.expandedEntry == entryRef
        bin.checkboxControls[entryRef] = TP.UI:CreateDialogCheckbox(bin.scrollChild,
            0, y, 28, bin.selected[entryRef], function()
                disarmDelete()
                bin.selected[entryRef] = not bin.selected[entryRef]
                updateSelectionUI(entryRef)
            end, pool, "binSelectRow", palette)
        local row = createCompactListButton(bin.scrollChild,
            (expanded and "−  " or "+  ") .. tostring(item.title), 36, y, 556, 28, function()
                local state = capture_list(bin)
                bin.expandedEntry = not expanded and entryRef or nil
                renderRows(state)
            end, pool, "binAssignmentRow", palette)
        row.tpTone = expanded and "active" or nil
        setCustomButtonEnabled(row, true, palette)
        row.label:ClearAnchors()
        row.label:SetAnchor(TOPLEFT, row, TOPLEFT, 0, 0)
        row.label:SetAnchor(BOTTOMRIGHT, row, BOTTOMRIGHT, -176, 0)
        row.label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        local category = createLabel(bin.scrollChild, item.heading, 424, y, 168, 28,
            "ZoFontGameSmall", palette.section, TEXT_ALIGN_RIGHT, pool, "binAssignmentCategory")
        category:SetDrawLevel(3)
        category:SetMouseEnabled(false)
        if TEXT_WRAP_MODE_ELLIPSIS then
            row.label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
            category:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        end
    end
    renderRows = function(scrollState)
        disarmDelete()
        local trash, rows, y = getTrash(), {}, 0
        if #trash == 0 then
            TP.VirtualList.AddRow(rows, {kind = "label", text = "The Bin is empty.",
                x = 12, width = 580, font = "ZoFontGame", color = palette.text, poolKey = "binEmptyState"},
                "bin-empty", 12, 36)
            y = 58
        else
            local trialGroups, trialGroupOrder = {}, {}
            for trashIndex, entry in ipairs(trash) do
                local safeEntry = type(entry) == "table" and entry or {}
                local trialKey = type(safeEntry.trialKey) == "string" and safeEntry.trialKey or nil
                local groupKey = trialKey or "__unknown_trial__"
                local group = trialGroups[groupKey]
                if not group then
                    group = {
                        key = groupKey,
                        trialKey = trialKey,
                        label = trialKey and TP.GetCustomTrialName(trialKey) or nil,
                        entries = {},
                    }
                    group.label = group.label or "Unknown group"
                    trialGroups[groupKey] = group
                    table.insert(trialGroupOrder, group)
                end
                table.insert(group.entries, {entry = entry, originalIndex = trashIndex})
            end

            for groupIndex, group in ipairs(trialGroupOrder) do
                if groupIndex > 1 then y = y + 8 end
                TP.VirtualList.AddRow(rows, {kind = "heading",
                    text = tostring(group.label) .. "  ·  " .. tostring(#group.entries)},
                    "bin-trial:" .. tostring(group.key), y, 30)
                y = y + 34
                for _, groupedEntry in ipairs(group.entries) do
                    local entryRef = groupedEntry.entry
                    local mechanic = type(entryRef) == "table" and entryRef.mechanic
                    local entryKey = type(entryRef) == "table" and ("bin-entry:" .. tostring(entryRef))
                        or ("bin-entry:damaged:" .. tostring(groupedEntry.originalIndex) .. ":" .. tostring(entryRef))
                    TP.VirtualList.AddRow(rows, {kind = "assignment", entryRef = entryRef,
                        title = type(mechanic) == "table" and mechanic.title or "Damaged assignment",
                        heading = TP.GetTrashAssignmentHeading(entryRef)},
                        entryKey .. ":check", y, 28)
                    y = y + 29
                    if bin.expandedEntry == entryRef then
                        y = describeBinAssignmentPreview(rows, entryRef, entryKey, y, palette)
                    end
                    y = y + 1
                end
            end
        end
        bin.virtualList:SetLayout(rows, CHILD_WINDOW_CONTENT_WIDTH,
            math.max(listHeight, y + 4), scrollState, bindRow)
        updateSelectionUI()
    end

    local selectAll, clearSelection = createSelectionToolbarButtons(bin, function()
        disarmDelete()
        bin.selected = {}
        for _, entry in ipairs(getTrash()) do bin.selected[entry] = true end
        updateSelectionUI()
    end, function()
        disarmDelete()
        bin.selected = {}
        updateSelectionUI()
    end, TP.UI, "binSelectAllButton", "binClearButton")
    bin.selectAllButton = selectAll
    bin.clearButton = clearSelection

    local restoreSelected = createButton(bin, "Restore selected", 276, CHILD_WINDOW_FOOTER_Y, 126, CHILD_WINDOW_FOOTER_HEIGHT, function()
        local selectedCount = TP.CountSelected(getTrash(), bin.selected)
        if selectedCount == 0 then
            TP.NotifyWarning(nil, "Select at least one Bin entry to restore.")
            return
        end
        local state = capture_list(bin)
        local restored, failed, savedDataError = 0, 0, false

        local index = 1
        while index <= #getTrash() do
            local entryRef = getTrash()[index]
            if bin.selected[entryRef] then
                local ok, reason = TP.RestoreCustomAssignmentFromTrash(index)
                if ok then
                    restored = restored + 1
                else
                    failed = failed + 1
                    if reason == "SAVED_DATA_NOT_READY" or reason == "TRASH_ENTRY_DAMAGED"
                        or reason == "TRASH_INVALID_POSITIONS" then
                        savedDataError = true
                    end
                    index = index + 1
                end
            else
                index = index + 1
            end
        end
        bin.selected = {}
        bin.expandedEntry = nil
        disarmDelete()
        if restored > 0 and TP.UI and TP.UI.PopulateMechanicList then
            TP.UI:PopulateMechanicList()
        end
        if savedDataError then
            TP.NotifyError("TP-DATA-003")
            if restored > 0 then
                local restoredVerb = restored == 1 and " was" or " were"
                TP.NotifyInfo(formatCount(restored, "assignment", "assignments") .. restoredVerb
                    .. " restored. Other entries remain in the Bin.")
            end
        elseif failed > 0 then
            local restoredVerb = restored == 1 and " was" or " were"
            TP.NotifyWarning(nil, formatCount(restored, "assignment", "assignments") .. restoredVerb
                .. " restored. " .. tostring(failed) .. " could not be restored and remain in the Bin. "
                .. "If the original group is missing, recreate it and try again.")
        elseif restored > 0 then
            TP.NotifySuccess(formatCount(restored, "assignment", "assignments") .. " restored from the Bin.")
        else
            TP.NotifyWarning(nil, "No assignments could be restored. The Bin entries were kept.")
        end
        renderRows(state)
    end, TP.UI, "binRestoreSelectedButton")
    bin.restoreSelectedButton = restoreSelected

    local deleteSelected
    deleteSelected = createButton(bin, "Delete selected", 412, CHILD_WINDOW_FOOTER_Y, 122, CHILD_WINDOW_FOOTER_HEIGHT, function()
        local selectedCount = TP.CountSelected(getTrash(), bin.selected)
        if selectedCount == 0 then
            TP.NotifyWarning(nil, "Select at least one Bin entry to delete.")
            return
        end
        if not bin.deleteSelectedArmed then
            bin.deleteSelectedArmed = true
            deleteSelected.label:SetText("Confirm (" .. tostring(selectedCount) .. ")")
            return
        end
        local state = capture_list(bin)
        local deleted, failed, savedDataError = 0, 0, false

        local trash = getTrash()
        for index = #trash, 1, -1 do
            local entryRef = trash[index]
            if bin.selected[entryRef] then
                local ok, reason = TP.DeleteCustomAssignmentTrashEntry(index)
                if ok then
                    deleted = deleted + 1
                else
                    failed = failed + 1
                    if reason == "SAVED_DATA_NOT_READY" then savedDataError = true end
                end
            end
        end
        bin.selected = {}
        bin.expandedEntry = nil
        disarmDelete()
        if savedDataError then
            TP.NotifyError("TP-DATA-003")
            if deleted > 0 then
                local deletedVerb = deleted == 1 and " was" or " were"
                local summary = formatCount(deleted, "assignment", "assignments") .. deletedVerb
                    .. " permanently deleted from the Bin."
                if failed > 0 then
                    summary = summary .. " Other entries could not be deleted and remain in the Bin."
                end
                TP.NotifyInfo(summary)
            end
        elseif failed > 0 then
            local deletedVerb = deleted == 1 and " was" or " were"
            TP.NotifyWarning(nil, formatCount(deleted, "assignment", "assignments") .. deletedVerb
                .. " permanently deleted. " .. tostring(failed) .. " could not be deleted and remain in the Bin. "
                .. "Refresh the Bin and try again.")
        elseif deleted > 0 then
            TP.NotifySuccess(formatCount(deleted, "assignment", "assignments") .. " permanently deleted from the Bin.")
        else
            TP.NotifyWarning(nil, "No Bin entries could be deleted. Refresh the Bin and try again.")
        end
        renderRows(state)
    end, TP.UI, "binDeleteSelectedButton")
    deleteSelected.tpTone = "danger"
    bin.deleteSelectedButton = deleteSelected

    local close = createButton(bin, "Close", 544, CHILD_WINDOW_FOOTER_Y, 78, CHILD_WINDOW_FOOTER_HEIGHT, function()
        hideChildWindow(bin)
        disarmDelete()
    end, TP.UI, "binCloseButton")

    for _, control in ipairs({instruction, status, selectAll, clearSelection,
        restoreSelected, deleteSelected, close}) do
        table.insert(bin.controls, control)
    end

    bin:SetHandler("OnHide", function()
        disarmDelete()
        bin.virtualList:ReleaseAll()
    end)
    bin:SetHandler("OnShow", function() bin.virtualList:RefreshVisible() end)
    renderRows({offset = 0, anchors = {}})
    showChildWindow(bin)
end

local ORGANIZER_LAYOUT = {
    headingHeight = 32,
    assignmentHeight = 30,
    name = {x = 10, width = 294},
    assignmentName = {x = 36, width = 268},
    origin = {x = 310, width = 66},
    items = {x = 380, width = 30},
    visibility = {x = 414, width = 104},
    up = {x = 520, width = 34},
    down = {x = 558, width = 34},
}

local function showCustomAssignmentManager()
    local existingManager = TP.CustomAssignmentManagerWindow
    if existingManager and not existingManager:IsHidden() then
        hideChildWindow(existingManager)
        return
    end
    if not ensureTables() then return end

    local ui = TP.UI
    local options = getAssignmentTrialOptions()
    local filter = ui.myAssignmentsTrialKey or options[1].key
    local manager = TP.CustomAssignmentManagerWindow
    if not manager then
        manager = TP.UI:CreateChildWindow("TrialPositionsCustomAssignmentManager")
        TP.CustomAssignmentManagerWindow = manager
        if TP.UI and TP.UI.RegisterScalableMenu then TP.UI:RegisterScalableMenu(manager) end
    end

    prepareStandardChildWindow(manager, "ORGANIZE ASSIGNMENTS")
    applySavedWindowOpacity(manager)

    local listTop = CHILD_WINDOW_LIST_TOP + 36
    local listHeight = CHILD_WINDOW_LIST_HEIGHT - 36
    local scrollOk, scrollError = ensureDialogScrollContainer(
        manager, "TrialPositionsCustomManagerScrollViewport", CHILD_WINDOW_MARGIN, listTop,
        CHILD_WINDOW_CONTENT_WIDTH, listHeight)
    if not scrollOk then
        TP.NotifyError("TP-CUSTOM-004")
        return
    end

    local palette = TP.UI:GetPalette()
    local layout = ORGANIZER_LAYOUT
    manager.controls = manager.controls or {}
    manager.checkboxControls = manager.checkboxControls or {}
    manager.virtualList = manager.virtualList or TP.VirtualList.New(manager, nil, function(row)
        if row.mechanic and row.entryKey then manager.checkboxControls[row.entryKey] = nil end
    end)
    TP.UI:BeginListControlReuse()

    for _, control in ipairs(manager.controls) do control:SetHidden(true) end
    manager.controls = {}
    local function keep(control)
        table.insert(manager.controls, control)
        return control
    end
    local function tool(label, x, y, width, poolKey)
        return keep(createButton(manager, label, x, y, width, 28, function() end, ui, poolKey))
    end
    local toolbarY = 44
    local trialButton = tool("", 18, toolbarY, 252, "organizerTrial")
    manager.selectionLabel = keep(createLabel(manager, "", 282, toolbarY, 160, 28,
        "ZoFontGameSmall", palette.section, TEXT_ALIGN_RIGHT, ui, "customOrganizerSelectionLabel"))
    manager.selectAllButton, manager.clearButton = createSelectionToolbarButtons(manager,
        function() end, function() end, ui, "customOrganizerSelectAllButton", "customOrganizerClearButton", toolbarY)
    -- Fixed instructions and column labels remain visible while the rows scroll.
    keep(createLabel(manager,
        "↑ / ↓  Move within or between headings  ·  Click to preview  ·  Right-click custom entries",
        CHILD_WINDOW_MARGIN, 77, CHILD_WINDOW_CONTENT_WIDTH, 18,
        "ZoFontGameSmall", palette.text, nil, ui, "organizerHint"))
    keep(createLabel(manager,
        "Hiding a heading also hides all its assignments.",
        CHILD_WINDOW_MARGIN, 95, CHILD_WINDOW_CONTENT_WIDTH, 18,
        "ZoFontGameSmall", palette.section, nil, ui, "organizerVisibilityHint"))
    keep(manager.selectAllButton)
    keep(manager.clearButton)
    local function column(text, geometry, key, align)
        keep(createLabel(manager, text, CHILD_WINDOW_MARGIN + geometry.x, 116, geometry.width, 22,
            "ZoFontGameSmall", palette.section, align or TEXT_ALIGN_CENTER, ui, key))
    end
    column("Heading / Assignment", layout.name, "organizerColumnName", TEXT_ALIGN_LEFT)
    column("Origin", layout.origin, "organizerColumnOrigin")
    column("Items", layout.items, "organizerColumnItems")
    column("Visibility", layout.visibility, "organizerColumnVisibility")
    column("Order", {x = layout.up.x, width = layout.down.x + layout.down.width - layout.up.x},
        "organizerColumnOrder")
    local edit = keep(Dialogs.createEditBox(manager, "", 18, CHILD_WINDOW_FOOTER_Y, 192, 28, 32,
        ui, "organizerHeadingBg", "organizerHeadingInput"))
    keep(edit.background)
    edit:SetDefaultText("New custom heading")
    edit:SetDefaultTextColor(unpack(palette.section))
    local addButton = tool("+ Heading", 216, CHILD_WINDOW_FOOTER_Y, 110, "organizerAddHeading")
    manager.deleteButton = tool("Move selected to Bin", 336, CHILD_WINDOW_FOOTER_Y, 192, "customOrganizerDeleteButton")
    manager.closeButton = tool("Close", 536, CHILD_WINDOW_FOOTER_Y, 86, "customOrganizerCloseButton")
    local footerHint = keep(createLabel(manager, "Select a trial to add headings.", 18, CHILD_WINDOW_FOOTER_Y,
        310, 28, "ZoFontGameSmall", palette.section, nil, ui, "organizerFooterHint"))

    manager.entries = {}
    manager.selected = {}
    manager.deleteArmed = false
    manager.expandedEntryKey = nil

    local function disarmDelete()
        manager.deleteArmed = false
        if manager.deleteButton and manager.deleteButton.label then
            manager.deleteButton.label:SetText("Move selected to Bin")
        end
    end

    local function updateSelectionUI(changedEntryKey)
        local count = TP.CountSelected(manager.entries, manager.selected, selectionKey)
        refreshCheckboxes(manager, changedEntryKey)
        manager.selectionLabel:SetText(string.format("Custom selected: %d / %d", count, #manager.entries))
        setCustomButtonEnabled(manager.selectAllButton, #manager.entries > count)
        setCustomButtonEnabled(manager.clearButton, count > 0)
        setCustomButtonEnabled(manager.deleteButton, count > 0)
        if not manager.deleteArmed then
            manager.deleteButton.label:SetText("Move selected to Bin")
        end
    end

    local renderList

    local function refreshAfterChange(anchor, delta)
        disarmDelete()
        local state = capture_list(manager)
        if anchor then state.anchors = {{key = anchor, screenDelta = delta or 64}} end
        renderList(state)
        if ui.activeTab == "builtIn" then ui:PopulateMechanicList() end
    end

    local function chooseTrial(key)
        filter = key
        manager.selected, manager.expandedEntryKey = {}, nil
        ui:ReleaseChildWindowFocus(manager)
        edit:SetText("")
        disarmDelete()
        renderList({offset = 0})
    end
    trialButton.tpDialogAction = function()
        local choices = {{label = "All trials & Non-Trials", selected = not filter,
            callback = function() chooseTrial(nil) end}}
        for _, option in ipairs(options) do
            local key = option.key
            choices[#choices + 1] = {label = option.label, selected = filter == key,
                callback = function() chooseTrial(key) end}
        end
        ui:ShowThemedMenu(trialButton, choices, {parentWindow = manager, width = 252, placement = "dropdown"})
    end

    local function headingKey(key, name)
        return "organize-heading:" .. key .. ":" .. name
    end
    local function addHeading()
        if not filter then return end
        local pos, err = ui:EditHeading(filter, "add", nil, edit:GetText())
        if not pos then
            TP.NotifyWarning(nil, err)
            return
        end
        edit:SetText("")
        ui:ReleaseChildWindowFocus(manager)
        refreshAfterChange(headingKey(filter, ui:OrganizerGroups(filter)[pos].name))
    end
    edit:SetHandler("OnEnter", addHeading)
    addButton.tpDialogAction = addHeading

    local function changeRow(item, action, value)
        if item.kind == "section" then
            if not ui:EditHeading(item.trialKey, action, item.index, value) then return end
        elseif not ui:OrganizeAssignment(item.trialKey, item.id, action, value) then
            return
        end
        if action == "move" then
            local _, offset = manager.scrollArea:GetScrollOffsets()
            refreshAfterChange(item.tpScrollAnchorKey, item.tpScrollAnchorY - (offset or 0))
        else
            refreshAfterChange(action == "assign" and item.tpScrollAnchorKey or nil)
        end
    end

    local function deleteSelected()
        local selectedCount = TP.CountSelected(manager.entries, manager.selected, selectionKey)
        if selectedCount == 0 then
            disarmDelete()
            TP.NotifyWarning(nil, "Select at least one custom assignment to move to the Bin.")
            return
        end
        if not manager.deleteArmed then
            manager.deleteArmed = true
            manager.deleteButton.label:SetText("Confirm move to Bin (" .. tostring(selectedCount) .. ")")
            return
        end
        local scrollState = capture_list(manager)
        local selectedEntries = {}
        for _, entry in ipairs(manager.entries) do
            if manager.selected[entry.selectionKey] then
                table.insert(selectedEntries, entry)
            end
        end
        local moved, failed, savedDataError = 0, 0, false

        for index = #selectedEntries, 1, -1 do
            local entry = selectedEntries[index]
            local ok, reason = TP.DeleteCustomAssignmentToTrash(entry.trialKey, entry.mechanic.id)
            if ok then
                moved = moved + 1
            else
                failed = failed + 1
                if reason == "SAVED_DATA_NOT_READY" then savedDataError = true end
            end
        end
        manager.selected = {}
        manager.expandedEntryKey = nil
        disarmDelete()
        renderList(scrollState)
        if TP.UI and TP.UI.PopulateMechanicList then TP.UI:PopulateMechanicList() end
        local retentionMessage = " The Bin keeps only the 20 most recent entries; older entries are discarded."
        if savedDataError then
            TP.NotifyError("TP-DATA-003")
            if moved > 0 then
                local movedVerb = moved == 1 and " was" or " were"
                local summary = formatCount(moved, "custom assignment", "custom assignments") .. movedVerb
                    .. " moved to the Bin."
                if failed > 0 then
                    summary = summary .. " Other assignments could not be moved."
                end
                TP.NotifyInfo(summary .. retentionMessage)
            end
        elseif failed > 0 then
            local movedVerb = moved == 1 and " was" or " were"
            TP.NotifyWarning(nil, formatCount(moved, "custom assignment", "custom assignments") .. movedVerb
                .. " moved to the Bin. " .. tostring(failed) .. " could not be moved. "
                .. "Refresh the list and try again." .. retentionMessage)
        elseif moved > 0 then
            TP.NotifySuccess(formatCount(moved, "custom assignment", "custom assignments")
                .. " moved to the Bin." .. retentionMessage)
        else
            TP.NotifyWarning(nil, "No custom assignments could be moved to the Bin. Refresh the list and try again.")
        end
    end

    local function bindRow(item, pool)
        local y = item.tpScrollAnchorY
        local parent = manager.scrollChild
        local contentWidth = CHILD_WINDOW_CONTENT_WIDTH
        if item.kind == "heading" then
            bindTrialListHeading(parent, item, pool, palette, "customOrganizerTrialHeading")
            return
        elseif item.kind == "empty" then
            createLabel(manager.scrollChild, item.text, 12, y, contentWidth - 24, 34,
                "ZoFontGameSmall", palette.text, nil, pool, "customOrganizerEmptyState")
            return
        elseif item.kind == "position" then
            local label
            if item.builtin then
                local zoneId = TP.GetCustomTrialZoneId(item.trialKey)
                local requiredRole = TP.GetRequiredRoleForPosition(zoneId, item.builtin, item.slotIndex)
                label = ui:CreateAssignmentSlotLabel(parent, pool, "defaultOrganizerPositionLabel",
                    item.tpScrollAnchorKey, y, 48, 18, TP.GetThemedFont("MEDIUM_FONT", 12),
                    item.assignment, item.assignment.name, item.position,
                    TP.GetRoleLabelForRoleId(requiredRole) or "DD", palette, false, 540)
                label:SetMouseEnabled(false)
            else
                label = createCustomAssignmentPositionLabel(TP.UI, item.trialKey, item.mechanic,
                    item.slotIndex, item.assignment, y, palette, false, true,
                    manager.scrollChild, nil, nil, pool)
            end
            label:SetAlpha(item.hidden and ui.DISABLED_BUTTON_ALPHA or 1)
            return
        end

        local section = item.kind == "section"
        local custom = item.mechanic
        local isCustom = section and item.isCustom == true or custom ~= nil
        local entryKey = item.entryKey
        local height = section and layout.headingHeight or layout.assignmentHeight
        local controlY = y + (height - 28) / 2
        local function rowButton(text, geometry, callback, poolKey)
            return createCompactListButton(parent, text, geometry.x, controlY, geometry.width, 28,
                callback, pool, poolKey, palette)
        end
        -- Heading bands establish the hierarchy; the accent and explicit Origin
        -- label identify a user-created heading without relying on color alone.
        local title
        if section then
            createListSurface(parent, pool, "organizerCategorySurface", 0, y, contentWidth - 8,
                height, palette.row, palette.rowEdge)
            if isCustom then
                local accent = createListSurface(parent, pool, "organizerCustomHeadingAccent", 0, y + 1, 3,
                    height - 2, palette.activeMark, palette.activeMark)
                accent:SetDrawLevel(1)
                local row
                local function headingMenu(anchor)
                    disarmDelete()
                    ui:ShowThemedMenu(anchor, {
                        {label = "Delete heading · move assignments to General", tone = "danger", callback = function()
                            changeRow(item, "delete", item.groupName)
                        end},
                    }, {parentWindow = manager, width = 360})
                end
                row = rowButton(item.groupName, layout.name, nil, "organizerCustomSection")
                row.tpDialogContextAction = function() headingMenu(row) end
                row.tpTone = "heading"
                setCustomButtonEnabled(row, true, palette)
                title = row.label
                title:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
            else
                title = createLabel(parent, item.groupName, layout.name.x, y, layout.name.width, height,
                    "ZoFontGame", palette.zoneText, nil, pool, "organizerSection")
            end
            title:SetFont(TP.GetThemedFont("BOLD_FONT", 14))
            title:SetColor(unpack(palette.zoneText))
            local count = createLabel(parent, tostring(item.count), layout.items.x, y, layout.items.width, height,
                "ZoFontGameSmall", palette.section, TEXT_ALIGN_CENTER, pool, "organizerCategoryCount")
            count:SetDrawLevel(2)
            count:SetAlpha(1)
        else
            -- All assignments can preview their slots; only custom assignments
            -- can be selected or edited and moved to the Bin.
            if custom then
                manager.checkboxControls[entryKey] = ui:CreateDialogCheckbox(parent, 0, y, height,
                    manager.selected[entryKey], function()
                        disarmDelete()
                        manager.selected[entryKey] = not manager.selected[entryKey]
                        updateSelectionUI(entryKey)
                    end, pool, "customOrganizerSelectRow", palette)
            end
            local expanded = manager.expandedEntryKey == entryKey
            local row = rowButton((expanded and "−  " or "+  ") .. item.title, layout.assignmentName, function()
                disarmDelete()
                local state = capture_list(manager)
                manager.expandedEntryKey = not expanded and entryKey or nil
                renderList(state)
            end, custom and "customOrganizerAssignmentRow" or "defaultOrganizerAssignmentRow")
            title = row.label
            title:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
            row.tpTone = item.hidden and "muted" or (expanded and "active" or nil)
            setCustomButtonEnabled(row, true, palette)
            if custom then
                local function assignmentMenu(anchor)
                    disarmDelete()
                    ui:ShowThemedMenu(anchor, {
                        {label = "Edit custom assignment", callback = function()
                            openMechanicEditor(item.trialKey, findMechanic(item.trialKey, custom.id), nil, manager)
                        end},
                        singleExportMenuEntry(item.trialKey, custom.id, manager),
                        {label = "Move to Bin", tone = "danger", callback = function()
                            local ok, reason = TP.DeleteCustomAssignmentToTrash(item.trialKey, custom.id)
                            if not ok then
                                if reason == "SAVED_DATA_NOT_READY" then TP.NotifyError("TP-DATA-003")
                                else TP.NotifyWarning("TP-CUSTOM-005") end
                                return
                            end
                            manager.selected[entryKey] = nil
                            if manager.expandedEntryKey == entryKey then manager.expandedEntryKey = nil end
                            refreshAfterChange()
                        end},
                    }, {parentWindow = manager})
                end
                row.tpDialogContextAction = function() assignmentMenu(row) end
            end
        end
        if title.SetWrapMode and TEXT_WRAP_MODE_ELLIPSIS then title:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS) end
        title:SetAlpha(item.hidden and 0.72 or 1)
        title:SetDrawLevel(3)

        -- Custom tags have theme-aware contrast. Default tags remain quiet but
        -- are always explicit, even when a heading or assignment is hidden.
        local origin = layout.origin
        if isCustom then
            local badge = createListSurface(parent, pool, "organizerCustomOriginSurface", origin.x + 3,
                y + (height - 20) / 2, origin.width - 6, 20, palette.activeRow, palette.activeEdge)
            badge:SetDrawLevel(1)
        end
        local originLabel = createLabel(parent, isCustom and "Custom" or "Default",
            origin.x, y, origin.width, height, "ZoFontGameSmall",
            isCustom and palette.activeText or palette.section, TEXT_ALIGN_CENTER, pool, "organizerOriginLabel")
        originLabel:SetAlpha(1)
        originLabel:SetDrawLevel(2)
        originLabel:SetMouseEnabled(false)

        if item.headingHidden then
            createLabel(parent, "Heading hidden", layout.visibility.x, y, layout.visibility.width, height,
                "ZoFontGameSmall", palette.section, TEXT_ALIGN_CENTER, pool, "organizerInheritedVisibility")
        else
            local action = item.hidden and "Show" or "Hide"
            local visibility = rowButton(action, layout.visibility,
                function() changeRow(item, "toggle") end, "organizerVisibility")
            visibility.tpTone = item.hidden and "active" or nil
            visibility.tpQuiet = not item.hidden
            setCustomButtonEnabled(visibility, true, palette)
        end
        if not section or item.index > 1 then
            local up = rowButton("↑", layout.up, function() changeRow(item, "move", -1) end, "customOrganizerMoveUp")
            local down = rowButton("↓", layout.down, function() changeRow(item, "move", 1) end, "customOrganizerMoveDown")
            local canUp = section and item.index > 2
                or not section and (item.index > 1 or item.sectionIndex > 1)
            local canDown = section and item.index < item.groupCount
                or not section and (item.index < item.groupCount or item.sectionIndex < item.sectionCount)
            setCustomButtonEnabled(up, canUp, palette)
            setCustomButtonEnabled(down, canDown, palette)
        end
    end

    -- Compute geometry and semantic anchors without creating any off-screen controls.
    renderList = function(scrollState)
        scrollState = scrollState or capture_list(manager)
        local rows, entries = {}, {}
        local y = 0
        -- Only a player preview needs fresh roster data, not list metadata.
        if manager.expandedEntryKey then TP.InvalidateGroupSnapshot() end
        local function addRow(item, key, height)
            TP.VirtualList.AddRow(rows, item, key, y, height)
        end

        local canAdd = filter ~= nil
        edit:SetHidden(not canAdd)
        edit.background:SetHidden(not canAdd)
        addButton:SetHidden(not canAdd)
        footerHint:SetHidden(canAdd)
        trialButton.label:SetText((filter and TP.GetCustomTrialName(filter) or "All trials & Non-Trials") .. "  v")

        local function appendAssignment(key, entry, index, count, sectionIndex, sectionCount)
            local custom = entry.custom
            local entryKey = key .. "\31" .. (custom and tostring(custom.id) or entry.id)
            addRow({kind = "assignment", mechanic = custom, trialKey = key, title = entry.title,
                entryKey = entryKey, index = index, groupCount = count, id = entry.id,
                sectionIndex = sectionIndex, sectionCount = sectionCount,
                groupName = entry.groupName, hidden = entry.effectiveHidden, headingHidden = entry.headingHidden},
                "organize-row:" .. key .. ":" .. entry.id, layout.assignmentHeight)
            y = y + layout.assignmentHeight + 1
            if manager.expandedEntryKey == entryKey then
                local positions, savedRows, prefix
                if custom then
                    local savedTrial = TP.SV.customAssignments and TP.SV.customAssignments[key]
                    savedRows = savedTrial and savedTrial[custom.id]
                    positions, prefix = custom.positions, "custom-position:"
                elseif entry.builtin then
                    local zoneId = TP.GetCustomTrialZoneId(key)
                    local savedZone = TP.savedAssignments and TP.savedAssignments[zoneId]
                    savedRows = savedZone and savedZone[entry.builtin]
                    positions = TP.GetMechanicPositions(zoneId, entry.builtin)
                    prefix = "organize-default-position:"
                end
                for slotIndex, position in ipairs(positions or {}) do
                    local stored = type(savedRows) == "table" and savedRows[slotIndex] or nil
                    local assignment = TP.NormalizeAssignmentRow(copyTable(stored))
                    addRow({kind = "position", mechanic = custom, builtin = entry.builtin,
                        trialKey = key, position = position, slotIndex = slotIndex,
                        assignment = assignment, hidden = entry.effectiveHidden},
                        prefix .. entryKey .. ":" .. slotIndex, 18)
                    y = y + 18
                end
                y = y + 4
            end
        end
        for _, option in ipairs(options) do
            local key = option.key
            if not filter or filter == key then
                if not filter then
                    if y > 0 then y = y + 8 end
                    addRow({kind = "heading", text = option.label}, "organize-trial:" .. key, 30)
                    y = y + 34
                end
                local groups = ui:OrganizerGroups(key)
                for i, group in ipairs(groups) do
                    addRow({kind = "section", text = group.name .. "  (" .. #group .. ")", count = #group,
                        hidden = group.hidden, isCustom = group.isCustom, groupName = group.name,
                        trialKey = key, index = i, groupCount = #groups},
                        headingKey(key, group.name), layout.headingHeight)
                    y = y + layout.headingHeight + 3
                    for j, entry in ipairs(group) do
                        addCustomEntry(entries, option, group, entry)
                        appendAssignment(key, entry, j, #group, i, #groups)
                    end
                    y = y + 5
                end
            end
        end
        if #rows == 0 then
            y = 12
            addRow({kind = "empty",
                text = "No custom assignments yet. Create one or import an assignment first."},
                "organize-empty", 34)
            y = 58
        end
        manager.entries = entries
        manager.virtualList:SetLayout(rows, CHILD_WINDOW_CONTENT_WIDTH,
            math.max(listHeight, y + 8), scrollState, bindRow)
        updateSelectionUI()
    end

    manager.selectAllButton:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
        if mouseButton ~= MOUSE_BUTTON_INDEX_LEFT or not upInside then return end
        disarmDelete()
        manager.selected = {}
        for _, entry in ipairs(manager.entries) do manager.selected[entry.selectionKey] = true end
        updateSelectionUI()
    end)
    manager.clearButton:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
        if mouseButton ~= MOUSE_BUTTON_INDEX_LEFT or not upInside then return end
        disarmDelete()
        manager.selected = {}
        updateSelectionUI()
    end)
    manager.deleteButton:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
        if mouseButton == MOUSE_BUTTON_INDEX_LEFT and upInside then deleteSelected() end
    end)
    manager.refresh = function()
        if not manager:IsHidden() then renderList(capture_list(manager)) end
    end
    manager.closeButton:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
        if mouseButton == MOUSE_BUTTON_INDEX_LEFT and upInside then hideChildWindow(manager) end
    end)
    manager:SetHandler("OnHide", function()
        disarmDelete()
        manager.virtualList:ReleaseAll()
    end)
    manager:SetHandler("OnShow", function()
        manager.virtualList:RefreshVisible()
    end)

    renderList({offset = 0, anchors = {}})
    showChildWindow(manager)
end

local function populateCustomMechanicList(UI)
    if not UI.window or not UI.container then UI:Create() end
    if not ensureTables() then return end
    local palette = UI:GetPalette()
    local layout = CREATE_PANEL_LAYOUT
    local y = 0

    y = y + layout.topInset

    local heading = UI:AcquireListControl(UI.container, CT_LABEL, "customCreateHeading")
    heading:SetAnchor(TOPLEFT, UI.container, TOPLEFT, 0, y)
    heading:SetDimensions(150, layout.headingHeight)
    heading:SetFont(customPlainFont("ZoFontGame"))
    heading:SetText("MANAGE")
    heading:SetColor(unpack(palette.section))
    table.insert(UI.buttons, heading)
    y = y + layout.headingHeight + layout.headingGap

    local createRowY = y
    local createAssignmentButton = createButton(UI.container, "+ Create Custom", 0, createRowY, 1, layout.buttonHeight, function()
        openMechanicEditor(nil, nil)
    end, UI, "customCreateAssignmentButton")
    table.insert(UI.buttons, createAssignmentButton)

    local organizeButton = createButton(UI.container, "Organize", 0, createRowY, 1, layout.buttonHeight, function()
        showCustomAssignmentManager()
    end, UI, "customCreateOrganizeButton")
    table.insert(UI.buttons, organizeButton)

    y = createRowY + layout.buttonHeight + layout.rowGap
    local actionRowY = y

    local importButton = createButton(UI.container, "Import", 0, actionRowY, 1, layout.buttonHeight, function()
        openTransferWindow("import", "", nil, true)
    end, UI, "customCreateImportButton")
    local exportButton
    exportButton = createButton(UI.container, "Export", 0, actionRowY, 1, layout.buttonHeight, function()
        showExportTrialMenu(exportButton)
    end, UI, "customCreateExportButton")
    local binButton = createButton(UI.container, "Bin", 0, actionRowY, 1, layout.buttonHeight, function()
        showCustomAssignmentBin()
    end, UI, "customCreateBinButton")
    table.insert(UI.buttons, importButton)
    table.insert(UI.buttons, exportButton)
    table.insert(UI.buttons, binButton)

    UI.panelGridRows = {
        {
            controls = { createAssignmentButton, organizeButton },
            weights = { 1, 1 },
            y = createRowY,
        },
        {
            controls = { importButton, exportButton, binButton },
            weights = { 1, 1, 1 },
            y = actionRowY,
        },
    }

    -- Keep the chat preference separate from the assignment tools.
    y = actionRowY + layout.buttonHeight + 12
    local divider = UI:AcquireListControl(UI.container, CT_TEXTURE, "manageChatDivider")
    divider.tpLayoutHeight = 1
    divider.tpPanelWidthMode = "divider"
    divider:SetAnchor(TOPLEFT, UI.container, TOPLEFT, 0, y)
    divider:SetColor(unpack(palette.divider))
    divider:SetMouseEnabled(false)
    table.insert(UI.buttons, divider)

    y = y + 12
    local toggle
    toggle = createButton(UI.container, UI:ShowsSendButton() and "ON" or "OFF",
        0, y, 44, layout.buttonHeight, function()
            TP.SV.showAssignmentChatButton = not UI:ShowsSendButton()
            toggle.label:SetText(UI:ShowsSendButton() and "ON" or "OFF")
        end, UI, "manageSendToggle")
    local caption = createLabel(UI.container, "Show send button", 52, y, 202, layout.buttonHeight,
        "ZoFontGame", palette.text, nil, UI, "manageSendCaption")
    table.insert(UI.buttons, toggle)
    table.insert(UI.buttons, caption)
    UI.contentHeight = y + layout.buttonHeight + layout.bottomPadding
    UI.lastRenderedListView = "customCreate"
end

TP.UI.BuildManagementRows = populateCustomMechanicList
TP.UI.AppendCustomRows = appendCustomAssignmentsSection
TP.UI.GetSelectedCustomMechanicId = getSelectedCustomMechanicId

function TP.UI:HideCustomAssignmentTransientPopups()
    if TP.CustomMechanicEditor then hideAssignmentTrialMenu(TP.CustomMechanicEditor) end
end

function TP.UI:CloseCustomAssignmentChildWindows()
    self:HideAllChildWindows()
end

function TP.InitializeCustomAssignments()
    if not ensureTables() then return end
    if not TP.UI then return end
    migrateLegacyCustomTrials()

    EVENT_MANAGER:RegisterForEvent("TrialPositions_CustomWindowFocus", EVENT_GAME_FOCUS_CHANGED,
        function(_, hasFocus)
            if hasFocus or not TP.UI then return end
            for window in pairs(TP.UI.childWindows or {}) do
                TP.UI:ReleaseChildWindowFocus(window)
            end
            TP.UI:HideTransientPopups()
        end)

    TP.SV.customSelectedTrialKey = nil
    local selectedZoneId = TP.UI:GetSelectedZoneId()
    local currentTrialZoneId = TP.GetCurrentPlayerTrialZoneId()
    local savedMainTrialKey = TP.SV.myAssignmentsTrialKey
    local savedMainTrialKind, savedMainTrialZoneId = splitTrialKey(savedMainTrialKey)
    if currentTrialZoneId and TP.GetTrialData(currentTrialZoneId) then

        TP.UI.selectedZoneId = currentTrialZoneId
        TP.UI.zoneSelectionSource = "zone"
        TP.UI.myAssignmentsTrialKey = TP.GetCustomTrialKeyForZone(currentTrialZoneId)
    elseif savedMainTrialKey == NON_TRIALS_KEY then

        TP.UI.myAssignmentsTrialKey = NON_TRIALS_KEY
        TP.UI.customLastMechanicId = nil
        TP.UI.zoneSelectionSource = "manual"
    elseif savedMainTrialKind == "zone" and TP.GetTrialData(savedMainTrialZoneId) then

        TP.UI.selectedZoneId = savedMainTrialZoneId
        TP.UI.zoneSelectionSource = "zone"
        TP.UI.myAssignmentsTrialKey = savedMainTrialKey
    elseif selectedZoneId and TP.GetTrialData(selectedZoneId) then
        TP.UI.myAssignmentsTrialKey = TP.GetCustomTrialKeyForZone(selectedZoneId)
    else
        TP.UI.myAssignmentsTrialKey = TP.GetCustomTrialKeyForZone(TP.GetAlphabeticalFirstTrialZoneId())
    end
    TP.SV.myAssignmentsTrialKey = TP.UI.myAssignmentsTrialKey
    addAssignmentTabs(TP.UI)
    TP.UI:ApplyOpacity()

    if TP.UI.panelEnabled then TP.UI:PopulateMechanicList() end

    TP.RefreshActiveCustomAssignments = function(skipUI, requestedMechanicId)
        if not TP.UI then return false end

        if TP.UI.activeTab ~= "builtIn" then return false end
        local trialKey = TP.UI.myAssignmentsTrialKey
        local selectedMechanicId = getSelectedCustomMechanicId(TP.UI, trialKey)
        local mechanicId = requestedMechanicId or selectedMechanicId
        if not mechanicId or not trialKey then return false end

        local savedTrial = TP.SV.customAssignments[trialKey]
        if type(savedTrial) ~= "table" or type(savedTrial[mechanicId]) ~= "table" then
            return false
        end

        local mechanic = findMechanic(trialKey, mechanicId)
        if not mechanic then return false end
        TP.AssignCustomMechanic(trialKey, mechanicId, true, false, false, false, true)

        if not skipUI and TP.UI.PopulateMechanicList then
            TP.UI:PopulateMechanicList()
        end
        return true
    end
end
