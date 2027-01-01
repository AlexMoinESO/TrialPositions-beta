-- TrialPositions_Custom_Dialogs.lua
-- Common custom-assignment dialogs, editor and transfer window.

local TP = TrialPositions
local Model = TP.Custom.Model
local ROLE_ORDER = Model.ROLE_ORDER
local ROLE_LABELS = Model.ROLE_LABELS
local normalizeRequiredRole = Model.normalizeRequiredRole
local copyTable = Model.copyTable
local allocate_mechanic_id = Model.allocate_mechanic_id
local splitTrialKey = Model.splitTrialKey
local findMechanic = Model.findMechanic
local remapSavedCustomAssignmentsForPositionOrder = Model.remapSavedCustomAssignmentsForPositionOrder
local NON_TRIALS_KEY, NON_TRIALS_LABEL = TP.NON_TRIALS_KEY, TP.NON_TRIALS_LABEL
local MISSING = "@Missing"

local function formatCount(count, singular, plural)
    local value = math.max(0, math.floor(tonumber(count) or 0))
    return tostring(value) .. " " .. (value == 1 and singular or (plural or (singular .. "s")))
end

local CHILD_WINDOW_WIDTH = 640
local CHILD_WINDOW_HEIGHT = 620
local CHILD_WINDOW_MARGIN = 18
local CHILD_WINDOW_CONTENT_WIDTH = CHILD_WINDOW_WIDTH - (CHILD_WINDOW_MARGIN * 2)
local CHILD_WINDOW_LIST_TOP = 104
local CHILD_WINDOW_FOOTER_Y = 570
local CHILD_WINDOW_FOOTER_HEIGHT = 32
local CHILD_WINDOW_CONTENT_BOTTOM = CHILD_WINDOW_FOOTER_Y - 20
local CHILD_WINDOW_LIST_HEIGHT = CHILD_WINDOW_CONTENT_BOTTOM - CHILD_WINDOW_LIST_TOP
local CHILD_WINDOW_EDITOR_LIST_TOP = 210
local CHILD_WINDOW_EDITOR_LIST_HEIGHT = CHILD_WINDOW_CONTENT_BOTTOM - CHILD_WINDOW_EDITOR_LIST_TOP
local CHILD_WINDOW_TRANSFER_EDIT_TOP = 126
local CHILD_WINDOW_TRANSFER_EDIT_HEIGHT = CHILD_WINDOW_CONTENT_BOTTOM - CHILD_WINDOW_TRANSFER_EDIT_TOP

local customPlainFont = TP.GetPlainThemedFont

local function formatTransferNumber(value)
    local digits = tostring(math.floor(tonumber(value) or 0))
    local formatted = digits:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (formatted:gsub("^,", ""))
end

local CREATE_PANEL_LAYOUT = {
    topInset = 10,
    headingHeight = 20,
    headingGap = 6,
    buttonHeight = 26,
    rowGap = 6,
    bottomPadding = 8,
}

local function createLabel(parent, text, x, y, width, height, font, color, alignment, poolUI, poolKey)
    local label = poolUI and poolUI:AcquireListControl(parent, CT_LABEL, poolKey)
        or WINDOW_MANAGER:CreateControl(nil, parent, CT_LABEL)
    label:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    label:SetDimensions(width, height)
    label:SetFont(customPlainFont(font or "ZoFontGame"))
    label:SetText(text or "")
    label:SetColor(unpack(color or {1, 1, 1, 1}))
    label:SetHorizontalAlignment(alignment or TEXT_ALIGN_LEFT)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    return label
end

local function releaseWindowEditFocus(window)
    if TP.UI and TP.UI.ReleaseChildWindowFocus then
        return TP.UI:ReleaseChildWindowFocus(window)
    end
    return false
end

local function showChildWindow(window)
    TP.UI:ShowChildWindow(window)
end

local function hideChildWindow(window)
    TP.UI:HideChildWindow(window)
end

local function setChildWindowEscapeHandler(edit, parentWindow)
    edit:SetHandler("OnEscape", function()
        TP.UI:CancelActiveChildWindow(parentWindow)
    end)
end

local function createEditBox(parent, text, x, y, width, height, maxChars, poolUI, backdropPoolKey, editPoolKey, escapeWindow)
    local palette = TP.UI and TP.UI:GetPalette() or nil
    local backdrop = poolUI and poolUI:AcquireListControl(parent, CT_BACKDROP, backdropPoolKey)
        or WINDOW_MANAGER:CreateControl(nil, parent, CT_BACKDROP)
    backdrop:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    backdrop:SetDimensions(width, height)
    backdrop:SetCenterColor(unpack(palette and (palette.editBackground or palette.row) or {0.12, 0.13, 0.16, 1}))
    backdrop:SetEdgeColor(unpack(palette and (palette.editBorder or palette.rowEdge) or {0.45, 0.48, 0.54, 1}))
    backdrop:SetEdgeTexture(nil, 1, 1, 1)
    local edit = poolUI and poolUI:AcquireListControl(parent, CT_EDITBOX, editPoolKey)
        or WINDOW_MANAGER:CreateControl(nil, parent, CT_EDITBOX)
    edit:SetAnchor(TOPLEFT, parent, TOPLEFT, x + 5, y)
    edit:SetDimensions(width - 10, height)
    edit:SetFont(customPlainFont("ZoFontGame"))

    edit:SetHandler("OnTextChanged", nil)
    edit:SetText(text or "")
    edit:SetMaxInputChars(maxChars or 100)
    edit:SetMouseEnabled(true)
    edit.tpKeyboardAllowed = true
    edit:SetKeyboardEnabled(false)
    edit:SetEditEnabled(true)
    edit:SetColor(unpack(palette and palette.text or {0.94, 0.95, 0.98, 1}))
    if TP.UI and TP.UI.StyleEditableField then TP.UI:StyleEditableField(edit, backdrop, palette, true) end
    edit:SetHandler("OnMouseDown", function(control)
        if control.TakeFocus then control:TakeFocus() end
    end)
    setChildWindowEscapeHandler(edit, escapeWindow or parent)
    edit.background = backdrop
    return edit
end

local function setCustomButtonEnabled(button, enabled, palette)
    if not button then return false end
    local isEnabled = enabled == true
    button.tpDisabled = not isEnabled

    if TP.UI and TP.UI.SetButtonEnabled then
        TP.UI:SetButtonEnabled(button, isEnabled)
    else
        button:SetEnabled(isEnabled)
        button:SetMouseEnabled(isEnabled)
        button:SetAlpha(isEnabled and 1 or 0.42)
    end
    palette = palette or (TP.UI and TP.UI.GetPalette and TP.UI:GetPalette())
    if palette then
        local edgeColor = palette.rowEdge
        local textColor = isEnabled and palette.text or (palette.zoneText or palette.section)

        if isEnabled and button.tpTone == "danger" then
            edgeColor = palette.clearText or palette.rowEdge
            textColor = palette.clearText or palette.text
        end
        if button.tpQuiet then
            if isEnabled and button.tpTone == "muted" then textColor = palette.section end
            if isEnabled and button.tpTone == "active" then textColor = palette.activeText end
        end
        if button.bg then
            if button.tpQuiet then
                button.bg:SetCenterColor(0, 0, 0, 0)
                button.bg:SetEdgeColor(0, 0, 0, 0)
            else
                button.bg:SetCenterColor(unpack(palette.row))
                button.bg:SetEdgeColor(unpack(edgeColor))
            end
        end
        if button.label then
            button.label:SetColor(unpack(textColor))
        end
    end
    return true
end

local function onDialogMouseEnter(control)
    if control.tpDisabled then return end
    local currentPalette = TP.UI and TP.UI.GetPalette and TP.UI:GetPalette()
    if not currentPalette then return end
    control.bg:SetCenterColor(unpack(currentPalette.hoverRow or currentPalette.row))
    control.bg:SetEdgeColor(unpack(currentPalette.hoverEdge or currentPalette.rowEdge))
    control.label:SetColor(unpack(currentPalette.hoverText or currentPalette.text))
end

local function onDialogMouseExit(control)
    local currentPalette = TP.UI and TP.UI.GetPalette and TP.UI:GetPalette()
    if not currentPalette then return end
    setCustomButtonEnabled(control, not control.tpDisabled, currentPalette)
end

local function onDialogMouseUp(control, mouseButton, upInside)
    if not upInside or control.tpDisabled then return end
    local callback
    if mouseButton == MOUSE_BUTTON_INDEX_LEFT then
        callback = control.tpDialogAction
    elseif mouseButton == MOUSE_BUTTON_INDEX_RIGHT then
        callback = control.tpDialogContextAction
    end
    if callback then callback() end
end

local function createButton(parent, text, x, y, width, height, callback, poolUI, poolKey)
    local button = poolUI and poolUI:AcquireListControl(parent, CT_BUTTON, poolKey)
        or WINDOW_MANAGER:CreateControl(nil, parent, CT_BUTTON)
    button:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    button:SetDimensions(width, height)
    if width and width >= 240 then button.tpPanelWidthMode = "full" end
    button.tpDisabled = false

    button.tpTone = nil
    button.tpQuiet = nil
    button.tpDialogContextAction = nil

    if TP.UI and TP.UI.SetButtonEnabled then
        TP.UI:SetButtonEnabled(button, true)
    else
        button:SetEnabled(true)
        button:SetMouseEnabled(true)
        button:SetAlpha(1)
    end
    local palette = TP.UI and TP.UI:GetPalette() or nil
    local bg = button.bg
    if not bg then
        bg = WINDOW_MANAGER:CreateControl(nil, button, CT_BACKDROP)
        bg:SetAnchorFill(button)
        button.bg = bg
    end
    bg:SetCenterColor(unpack(palette and palette.row or {0.16, 0.17, 0.20, 1}))
    bg:SetEdgeColor(unpack(palette and palette.rowEdge or {0.35, 0.37, 0.4, 1}))
    bg:SetEdgeTexture(nil, 1, 1, 1)
    if button.SetClickSound then button:SetClickSound("Click") end
    local label = button.label
    if not label then
        label = WINDOW_MANAGER:CreateControl(nil, button, CT_LABEL)
        button.label = label
    end
    if label.ClearAnchors then label:ClearAnchors() end
    label:SetAnchorFill(button)
    label:SetFont(customPlainFont("ZoFontGame"))
    label:SetText(text)
    label:SetAlpha(1)
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetColor(unpack(palette and palette.text or {0.9, 0.92, 0.96, 1}))

    button.tpDialogAction = callback
    if not button.tpDialogHandlers then
        button:SetHandler("OnMouseEnter", onDialogMouseEnter)
        button:SetHandler("OnMouseExit", onDialogMouseExit)
        button:SetHandler("OnMouseUp", onDialogMouseUp)
        button.tpDialogHandlers = true
    end
    return button
end

local function createSelectionToolbarButtons(parent, selectAllCallback, clearCallback,
    poolUI, selectAllPoolKey, clearPoolKey)
    local clearWidth, selectAllWidth, gap, rightInset = 66, 94, 8, 18
    local rightEdge = parent:GetWidth() - rightInset
    local clearButton = createButton(parent, "Clear", rightEdge - clearWidth, 68,
        clearWidth, 28, clearCallback, poolUI, clearPoolKey)
    local selectAllButton = createButton(parent, "Select all",
        rightEdge - clearWidth - gap - selectAllWidth, 68,
        selectAllWidth, 28, selectAllCallback, poolUI, selectAllPoolKey)
    return selectAllButton, clearButton
end

local function applyWindowPalette(window, titleText, windowWidth, windowHeight)
    local palette = TP.UI:GetPalette()
    windowWidth = tonumber(windowWidth) or CHILD_WINDOW_WIDTH
    windowHeight = tonumber(windowHeight) or CHILD_WINDOW_HEIGHT
    window:SetHidden(true)
    window:SetDimensions(windowWidth, windowHeight)
    window:SetMovable(true)
    window:SetMouseEnabled(true)
    window:SetClampedToScreen(true)
    window:ClearAnchors()
    window:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)

    local bg = WINDOW_MANAGER:CreateControl(nil, window, CT_BACKDROP)
    bg:SetAnchorFill(window)
    if TP.UI and TP.UI.SetBackdropPalette then
        TP.UI:SetBackdropPalette(bg, palette.background, palette.backgroundEdge)
    else
        bg:SetCenterColor(unpack(palette.background))
        bg:SetEdgeColor(unpack(palette.backgroundEdge))
    end
    bg:SetEdgeTexture(nil, 1, 1, 1)
    window.bg = bg

    local header = WINDOW_MANAGER:CreateControl(nil, window, CT_BACKDROP)
    header:SetDimensions(windowWidth, 36)
    header:SetAnchor(TOPLEFT, window, TOPLEFT, 0, 0)
    if TP.UI and TP.UI.SetBackdropPalette then
        TP.UI:SetBackdropPalette(header, palette.header, palette.headerEdge)
    else
        header:SetCenterColor(unpack(palette.header))
        header:SetEdgeColor(unpack(palette.headerEdge))
    end
    header:SetEdgeTexture(nil, 1, 1, 1)
    window.header = header
    window.headerLabel = createLabel(header, titleText, 14, 0, windowWidth - 28, 36, "ZoFontWinH4", palette.title)

    local footerDivider = WINDOW_MANAGER:CreateControl(nil, window, CT_BACKDROP)
    footerDivider:SetDimensions(windowWidth - (CHILD_WINDOW_MARGIN * 2), 1)
    footerDivider:SetAnchor(TOPLEFT, window, TOPLEFT, CHILD_WINDOW_MARGIN, CHILD_WINDOW_CONTENT_BOTTOM + 4)
    footerDivider:SetCenterColor(unpack(palette.backgroundEdge))
    footerDivider:SetEdgeColor(unpack(palette.backgroundEdge))
    footerDivider:SetEdgeTexture(nil, 1, 1, 1)
    window.footerDivider = footerDivider

end

local function applySavedWindowOpacity(window)
    if TP.UI and TP.UI.ApplyAuxiliaryWindowOpacity then
        TP.UI:ApplyAuxiliaryWindowOpacity(window)
    elseif window and window.SetAlpha then
        local opacity = TP.UI and TP.UI.GetWindowOpacityValue
            and TP.UI:GetWindowOpacityValue() or 95
        window:SetAlpha(opacity / 100)
    end
end

local function refreshWindowPalette(window, titleText, windowWidth, windowHeight)
    if not window then return end
    local palette = TP.UI:GetPalette()
    windowWidth = tonumber(windowWidth) or CHILD_WINDOW_WIDTH
    windowHeight = tonumber(windowHeight) or CHILD_WINDOW_HEIGHT
    window:SetDimensions(windowWidth, windowHeight)

    if not window.bg or not window.header then
        applyWindowPalette(window, titleText, windowWidth, windowHeight)
        return
    end

    if TP.UI and TP.UI.SetBackdropPalette then
        TP.UI:SetBackdropPalette(window.bg, palette.background, palette.backgroundEdge)
        TP.UI:SetBackdropPalette(window.header, palette.header, palette.headerEdge)
    else
        window.bg:SetCenterColor(unpack(palette.background))
        window.bg:SetEdgeColor(unpack(palette.backgroundEdge))
        window.header:SetCenterColor(unpack(palette.header))
        window.header:SetEdgeColor(unpack(palette.headerEdge))
    end
    window.header:SetDimensions(windowWidth, 36)
    if window.footerDivider then
        window.footerDivider:SetDimensions(windowWidth - (CHILD_WINDOW_MARGIN * 2), 1)
        window.footerDivider:SetCenterColor(unpack(palette.backgroundEdge))
        window.footerDivider:SetEdgeColor(unpack(palette.backgroundEdge))
    end
    if window.headerLabel then
        window.headerLabel:SetText(titleText or "")
        window.headerLabel:SetColor(unpack(palette.title))
        window.headerLabel:SetFont(customPlainFont("ZoFontWinH4"))
    end
end

local function prepareStandardChildWindow(window, titleText)
    if not window then return false end
    window:SetClampedToScreen(true)
    window:ClearAnchors()
    window:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    refreshWindowPalette(window, titleText, CHILD_WINDOW_WIDTH, CHILD_WINDOW_HEIGHT)
    return true
end

local function refreshButtonBasePalette(button, palette)
    if not button or not palette then return end
    setCustomButtonEnabled(button, not button.tpDisabled, palette)
end

local function ensureDialogScrollContainer(window, controlName, x, y, width, height)
    if not window then return false, "The dialog is unavailable." end
    if not TP.UI:EnsureScrollSurface(window, controlName, window, x, y, width, height) then
        return false, "The scroll content area could not be initialized."
    end
    return true
end

local function getAssignmentTrialOptions()
    local options = {}
    for _, item in ipairs(TP.GetSortedTrialZones()) do
        table.insert(options, {
            key = "zone:" .. tostring(item.zoneId),
            name = item.name,
            label = item.name,
            zoneId = tonumber(item.zoneId),
            kind = "builtin",
        })
    end
    table.insert(options, {
        key = NON_TRIALS_KEY,
        name = NON_TRIALS_LABEL,
        label = NON_TRIALS_LABEL,
        kind = "nonTrials",
    })
    return options
end

local function getSuggestedAssignmentTrialKey()
    local UI = TP.UI
    local savedKey = UI and UI.myAssignmentsTrialKey

    if savedKey == NON_TRIALS_KEY then return savedKey end
    local currentZoneId = UI and UI.GetSelectedZoneId and UI:GetSelectedZoneId()
        or TP.GetCurrentPlayerTrialZoneId()
    if currentZoneId and TP.GetTrialData(currentZoneId) then
        return "zone:" .. tostring(currentZoneId)
    end
    if savedKey and TP.GetCustomTrialName(savedKey) then return savedKey end
    local options = getAssignmentTrialOptions()
    return options[1] and options[1].key or nil
end

local function hideAssignmentTrialMenu(editor)
    local ui = TP.UI
    if ui.themedMenuAnchor == editor.trialButton and ui.themedMenuParent == editor then
        ui:HideThemedMenu()
    end
end

-- Keep trial selection on the same styled, anchored popup as category and role selection.
local function showAssignmentTrialMenu(anchor, editor)
    local ui = TP.UI
    local entries = {}
    for _, group in ipairs(getAssignmentTrialOptions()) do
        local key, name = group.key, group.name
        entries[#entries + 1] = {
            label = name,
            selected = editor.trialKey == key,
            callback = function()
                if editor.trialKey ~= key then
                    editor.trialKey = key
                    editor.category, editor.categoryExplicit = "General", false
                    editor.categoryButton.label:SetText("General  v")
                end
                editor.trialButton.label:SetText(name .. "  v")
            end,
        }
    end
    ui:ShowThemedMenu(anchor, entries,
        {parentWindow = editor, width = anchor:GetWidth(), placement = "dropdown"})
end

-- Match position names first for each row, then fall back to its original index.
local function openMechanicEditor(trialKey, mechanic, initialCategory, returnWindow)
    local UI = TP.UI
    if not UI then return end
    local editor = TP.CustomMechanicEditor
    if not mechanic and not trialKey and editor and not editor:IsHidden()
        and not editor.mechanicId then
        hideChildWindow(editor)
        return
    end
    if not editor then
        editor = TP.UI:CreateChildWindow("TrialPositionsCustomMechanicEditor")
        TP.CustomMechanicEditor = editor
        if UI.RegisterScalableMenu then UI:RegisterScalableMenu(editor) end
        editor:SetHandler("OnHide", function()
            hideAssignmentTrialMenu(editor)
            if UI.HideThemedMenuForParent then
                UI:HideThemedMenuForParent(editor)
            end
        end)
    end
    releaseWindowEditFocus(editor)
    hideAssignmentTrialMenu(editor)
    prepareStandardChildWindow(editor, mechanic and "EDIT CUSTOM ASSIGNMENT" or "CREATE CUSTOM ASSIGNMENT")

    UI:BeginListControlReuse()
    for _, control in ipairs(editor.controls or {}) do
        if control and control.SetHidden then control:SetHidden(true) end
    end
    editor.controls = {}
    editor.rows = {}
    applySavedWindowOpacity(editor)
    local scrollOk, scrollError = ensureDialogScrollContainer(
        editor, "TrialPositionsCustomEditorScrollViewport", CHILD_WINDOW_MARGIN,
        CHILD_WINDOW_EDITOR_LIST_TOP, CHILD_WINDOW_CONTENT_WIDTH, CHILD_WINDOW_EDITOR_LIST_HEIGHT)
    if not scrollOk then
        hideChildWindow(editor)
        TP.NotifyError("TP-CUSTOM-001")
        return
    end
    showChildWindow(editor)

    local palette = UI:GetPalette()
    local values = mechanic and copyTable(mechanic) or {
        title = "", positions = {{name = "", role = "dps"}}
    }
    local initialTrialKey = trialKey or getSuggestedAssignmentTrialKey()
    if not initialTrialKey or not TP.GetCustomTrialName(initialTrialKey)
        or not splitTrialKey(initialTrialKey) then
        hideChildWindow(editor)
        TP.NotifyWarning(nil, "Select a supported trial before adding a custom assignment.")
        return
    end

    editor.trialKey = initialTrialKey
    editor.sourceTrialKey = trialKey
    editor.mechanicId = mechanic and mechanic.id or nil
    editor.positionValues = values.positions or {}
    editor.category = mechanic and TP.GetAssignmentCategory(initialTrialKey, "c:" .. mechanic.id)
        or TP.ResolveAssignmentHeading(initialTrialKey, initialCategory, false)
    editor.categoryExplicit = mechanic ~= nil or initialCategory ~= nil

    local selectedTrialLabel = TP.GetCustomTrialName(initialTrialKey) or "Select Trial"

    table.insert(editor.controls, createLabel(editor, "TRIAL", 18, 48, 280, 22,
        "ZoFontGameSmall", palette.section, nil, UI, "editorTrialLabel"))
    editor.trialButton = createButton(editor, selectedTrialLabel .. "  v", 18, 70, 294, 28, function()
        if editor.mechanicId then
            TP.NotifyWarning(nil, "The trial cannot be changed while editing an existing custom assignment.")
            return
        end
        showAssignmentTrialMenu(editor.trialButton, editor)
    end, UI, "editorTrialButton")
    table.insert(editor.controls, editor.trialButton)
    setCustomButtonEnabled(editor.trialButton, not editor.mechanicId, palette)
    table.insert(editor.controls, createLabel(editor, "CATEGORY", 328, 48, 294, 22,
        "ZoFontGameSmall", palette.section, nil, UI, "editorCategoryLabel"))
    editor.categoryButton = createButton(editor, editor.category .. "  v", 328, 70, 294, 28, function()
        hideAssignmentTrialMenu(editor)
        UI:ShowAssignmentHeadingMenu(editor.categoryButton, editor, editor.trialKey, editor.category,
            function(name)
                editor.category, editor.categoryExplicit = name, true
                editor.categoryButton.label:SetText(name .. "  v")
            end)
    end, UI, "editorCategoryButton")
    table.insert(editor.controls, editor.categoryButton)
    for _, button in ipairs({editor.trialButton, editor.categoryButton}) do
        if button.label.SetWrapMode and TEXT_WRAP_MODE_ELLIPSIS then
            button.label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        end
    end

    table.insert(editor.controls, createLabel(editor, "NAME", 18, 108, 260, 22,
        "ZoFontGameSmall", palette.section, nil, UI, "editorAssignmentNameLabel"))
    editor.titleEdit = createEditBox(editor, values.title, 18, 130, 440, 28, 64,
        UI, "editorTitleBackdrop", "editorTitleEditBox")
    table.insert(editor.controls, editor.titleEdit.background)
    table.insert(editor.controls, editor.titleEdit)
    table.insert(editor.controls, createLabel(editor, "POSITIONS",
        18, 164, CHILD_WINDOW_CONTENT_WIDTH, 18, "ZoFontGameSmall", palette.section, nil, UI, "editorPositionsHeading"))
    table.insert(editor.controls, createLabel(editor,
        "One player per row · set a role · use ↑/↓ to reorder",
        18, 183, CHILD_WINDOW_CONTENT_WIDTH, 18, "ZoFontGameSmall", palette.text, nil, UI, "editorPositionsHelpLabel"))

    local function syncPositionValues()
        for index, row in ipairs(editor.rows or {}) do
            local value = editor.positionValues[index]
            if value and row.edit and row.edit.GetText then
                value.name = row.edit:GetText() or value.name or ""
            end
        end
    end

    local function getTemplatePositions(sourcePositions, roleSlots)
        local slotRoles = {}
        for roleName, slots in pairs(roleSlots or {}) do
            if type(slots) == "table" then
                for _, slotIndex in ipairs(slots) do
                    if type(slotIndex) == "number" then slotRoles[slotIndex] = roleName end
                end
            end
        end

        local copied = {}
        for index, sourcePosition in ipairs(sourcePositions or {}) do
            local name = type(sourcePosition) == "table" and sourcePosition.name or sourcePosition
            name = TP.TrimText(type(name) == "string" and name or "", 48)
            if name == "" then name = "Position " .. tostring(index) end
            local role = type(sourcePosition) == "table" and sourcePosition.role or slotRoles[index]

            if role ~= "tank" and role ~= "healer" and role ~= "dps" and role ~= "any" then
                role = "dps"
            end
            copied[#copied + 1] = {name = name, role = role}
        end
        return copied
    end

    local function showTemplateMenu(anchor, start)
        hideAssignmentTrialMenu(editor)
        local zoneId = TP.GetCustomTrialZoneId(editor.trialKey)
        local templates = {}
        for _, group in ipairs(UI:OrganizerGroups(editor.trialKey)) do
            for _, item in ipairs(group) do
                local source = item.custom or TP.GetMechanicDefinition(zoneId, item.builtin)
                if source and type(source.positions) == "table" then
                    templates[#templates + 1] = {
                        source = source,
                        category = group.name,
                        builtin = item.builtin,
                        title = item.title,
                    }
                end
            end
        end
        if #templates == 0 then
            TP.NotifyInfo("There are no saved templates for this trial yet.")
            return
        end
        start = start or 1
        local entries = {{header = true, label = "Copy positions from"}}
        local function page(label, index)
            entries[#entries + 1] = {label = label, callback = function()
                showTemplateMenu(anchor, index)
            end}
        end
        if start > 1 then page("Previous", start - 8) end
        for index = start, math.min(start + 7, #templates) do
            local template = templates[index]
            entries[#entries + 1] = {
                label = template.category .. " / " .. template.title
                    .. (template.builtin and " (Default)" or ""),
                callback = function()
                    local source = template.source
                    local roleSlots = template.builtin and source.assignment and source.assignment.roleSlots or nil
                    local copied = getTemplatePositions(source.positions, roleSlots)
                    if #copied == 0 then TP.NotifyWarning(nil, "This template has no positions to copy.") return end
                    if #copied > 12 then
                        TP.NotifyWarning(nil, "This template has more than 12 positions and cannot be copied. Use a smaller template.")
                        return
                    end
                    if not editor.categoryExplicit then
                        editor.category = template.category
                        editor.categoryButton.label:SetText(template.category .. "  v")
                    end
                    editor.positionValues = copied
                    if editor.rebuildRows then editor.rebuildRows(true) end
                end,
            }
        end
        if start + 8 <= #templates then page("Next", start + 8) end
        UI:ShowThemedMenu(anchor, entries, {width = 380, parentWindow = editor, placement = "dropdown"})
    end

    local templateButton
    templateButton = createButton(editor, "Copy Template", 470, 130, 152, 28, function()
        showTemplateMenu(templateButton)
    end, UI, "editorCopyTemplateButton")
    table.insert(editor.controls, templateButton)

    local rebuildRows
    rebuildRows = function(skipSync, scrollState)
        if not skipSync then syncPositionValues() end
        if not scrollState then
            scrollState = UI:CaptureSemanticScrollState(editor.scrollArea, editor.rowControls or {})
        end

        for _, row in ipairs(editor.rows or {}) do
            for _, control in ipairs(row.controls or {}) do
                if control and control.SetHidden then control:SetHidden(true) end
            end
        end
        editor.rows = {}
        editor.rowControls = {}
        UI:BeginListControlReuse()
        editor.controls = {}
        for _, control in ipairs(editor.baseControls or {}) do
            table.insert(editor.controls, control)
        end
        local startY = 4
        for index, position in ipairs(editor.positionValues) do
            local positionIndex = index
            local rowPosition = position
            local y = startY + (positionIndex - 1) * 31
            local numberLabel = createLabel(editor.scrollChild, tostring(positionIndex) .. ".", 0, y, 20, 26,
                "ZoFontGameSmall", palette.section, TEXT_ALIGN_CENTER, UI, "editorPositionNumber")
            local edit = createEditBox(editor.scrollChild, rowPosition.name, 26, y, 350, 26, 48,
                UI, "editorPositionBackdrop", "editorPositionEditBox", editor)
            edit:SetHandler("OnTextChanged", function(control)
                rowPosition.name = control:GetText() or ""
            end)
            local role = normalizeRequiredRole(rowPosition.role)
            rowPosition.role = role
            local roleButton
            roleButton = createButton(editor.scrollChild, ROLE_LABELS[role] .. "  v", 386, y, 98, 26, function()
                hideAssignmentTrialMenu(editor)
                local roleEntries = {}
                for _, roleName in ipairs(ROLE_ORDER) do
                    local selectedRole = roleName
                    table.insert(roleEntries, {
                        label = ROLE_LABELS[selectedRole],
                        selected = selectedRole == role,
                        callback = function()
                            role = selectedRole
                            rowPosition.role = role
                            roleButton.label:SetText(ROLE_LABELS[role] .. "  v")
                        end,
                    })
                end
                UI:ShowThemedMenu(roleButton, roleEntries, {width = 150, parentWindow = editor, placement = "dropdown"})
            end, UI, "editorPositionRoleButton")
            local upButton = createButton(editor.scrollChild, "↑", 492, y, 32, 26, function()
                if positionIndex <= 1 then return end
                syncPositionValues()
                editor.positionValues[positionIndex], editor.positionValues[positionIndex - 1] =
                    editor.positionValues[positionIndex - 1], editor.positionValues[positionIndex]
                rebuildRows(true)
            end, UI, "editorPositionUpButton")
            local downButton = createButton(editor.scrollChild, "↓", 530, y, 32, 26, function()
                if positionIndex >= #editor.positionValues then return end
                syncPositionValues()
                editor.positionValues[positionIndex], editor.positionValues[positionIndex + 1] =
                    editor.positionValues[positionIndex + 1], editor.positionValues[positionIndex]
                rebuildRows(true)
            end, UI, "editorPositionDownButton")
            setCustomButtonEnabled(upButton, positionIndex > 1, palette)
            setCustomButtonEnabled(downButton, positionIndex < #editor.positionValues, palette)
            local removeButton = createButton(editor.scrollChild, "×", 568, y, 32, 26, function()
                if #editor.positionValues <= 1 then return end
                syncPositionValues()
                table.remove(editor.positionValues, positionIndex)
                rebuildRows(true)
            end, UI, "editorPositionRemoveButton")
            setCustomButtonEnabled(removeButton, #editor.positionValues > 1, palette)
            local scrollAnchorKey = "editor-position:" .. tostring(rowPosition)
            numberLabel.tpScrollAnchorKey = scrollAnchorKey
            numberLabel.tpScrollAnchorY = y
            numberLabel.tpScrollAnchorHeight = 26
            table.insert(editor.rowControls, numberLabel)
            table.insert(editor.rows, {controls = {numberLabel, edit, edit.background, roleButton,
                upButton, downButton, removeButton}, edit = edit})
            table.insert(editor.controls, numberLabel)
            table.insert(editor.controls, edit.background)
            table.insert(editor.controls, edit)
            table.insert(editor.controls, roleButton)
            table.insert(editor.controls, upButton)
            table.insert(editor.controls, downButton)
            table.insert(editor.controls, removeButton)
        end
        if editor.addButton then
            setCustomButtonEnabled(editor.addButton, #editor.positionValues < 12, palette)
        end
        editor.contentHeight = math.max(CHILD_WINDOW_EDITOR_LIST_HEIGHT, startY + #editor.positionValues * 31 + 8)
        editor.scrollChild:SetDimensions(CHILD_WINDOW_CONTENT_WIDTH, editor.contentHeight)
        if UI.HideScrollDecorationsFor then
            UI:HideScrollDecorationsFor(editor.scrollViewport, editor.scrollArea)
        end
        UI:RestoreSemanticScrollState(
            editor.scrollViewport, editor.scrollArea, editor.rowControls, scrollState)
    end
    editor.rebuildRows = rebuildRows

    editor.addButton = createButton(editor, "+ Add Position", 18, CHILD_WINDOW_FOOTER_Y, 160, CHILD_WINDOW_FOOTER_HEIGHT, function()
        if #editor.positionValues >= 12 then return end
        table.insert(editor.positionValues, {name = "", role = "dps"})
        rebuildRows()
    end, UI, "editorAddButton")
    setCustomButtonEnabled(editor.addButton, #editor.positionValues < 12, palette)
    editor.saveButton = createButton(editor, "Save", 450, CHILD_WINDOW_FOOTER_Y, 82, CHILD_WINDOW_FOOTER_HEIGHT, function()
        local title = TP.TrimText(editor.titleEdit:GetText(), 64)
        if title == "" then TP.NotifyWarning(nil, "Enter a name for this custom assignment first.") return end
        if not TP.UTF8CharacterCount(title) then
            TP.NotifyWarning(nil, "Enter a valid text name for this custom assignment.")
            return
        end
        if not TP.GetCustomTrialName(editor.trialKey) then
            TP.NotifyWarning(nil, "Select a supported trial for this custom assignment.")
            return
        end
        local positions = {}
        for _, row in ipairs(editor.rows) do
            local name = TP.TrimText(row.edit:GetText(), 48)
            if name == "" then TP.NotifyWarning(nil, "Enter a name for every position before saving.") return end
            if not TP.UTF8CharacterCount(name) then
                TP.NotifyWarning(nil, "Enter valid text for every position before saving.")
                return
            end
            local originalIndex = #positions + 1
            local source = editor.positionValues[originalIndex]
            local role = normalizeRequiredRole(source and source.role)
            table.insert(positions, {name = name, role = role})
        end
        if #positions == 0 then TP.NotifyWarning(nil, "Add at least one position before saving this assignment.") return end

        local targetTrialKey = editor.trialKey
        local mechanics = TP.GetCustomMechanics(targetTrialKey)
        local saved
        if editor.mechanicId then
            saved = findMechanic(editor.sourceTrialKey or targetTrialKey, editor.mechanicId)
        end
        if not saved then
            saved = {id = allocate_mechanic_id()}
            table.insert(mechanics, saved)
        end
        saved.title = title
        TP.lastMechanicShown = nil
        UI.assignmentsManuallyCollapsed = false
        if editor.mechanicId then
            remapSavedCustomAssignmentsForPositionOrder(editor.sourceTrialKey or targetTrialKey, saved, positions)
        end
        saved.positions = positions
        local currentCategory = TP.GetAssignmentCategory(targetTrialKey, "c:" .. saved.id)
        if currentCategory ~= editor.category then
            UI:OrganizeAssignment(targetTrialKey, "c:" .. saved.id, "assign", editor.category)
        end
        TP.SetCustomAssignmentCategory(targetTrialKey, saved.id, editor.category, false)
        hideAssignmentTrialMenu(editor)
        hideChildWindow(editor)
        if targetTrialKey == NON_TRIALS_KEY then
            UI.nonTrialsLastMechanicId = saved.id
            UI.customLastMechanicId = nil
            UI.activeTab = "builtIn"
            UI.myAssignmentsTrialKey = NON_TRIALS_KEY
            TP.SV.myAssignmentsTrialKey = NON_TRIALS_KEY
            UI.zoneSelectionSource = "manual"
        else
            UI.customLastMechanicId = saved.id
            UI.activeTab = "builtIn"
            local targetZoneId = TP.GetCustomTrialZoneId(targetTrialKey)
            if targetZoneId then
                UI.selectedZoneId = targetZoneId
                UI.zoneSelectionSource = "manual"
            end
            UI.myAssignmentsTrialKey = targetTrialKey
            TP.SV.myAssignmentsTrialKey = targetTrialKey
        end
        local prefs = TP.SV.assignmentLists and TP.SV.assignmentLists[targetTrialKey]
        local hidden = prefs and prefs.hidden and prefs.hidden["c:" .. saved.id]
        if hidden then
            UI.customLastMechanicId = nil
            UI.nonTrialsLastMechanicId = nil
            UI.assignmentsManuallyCollapsed = true
            TP.NotifyWarning(nil, "Saved. Use Manage > Organize > Show to make this assignment visible.")
        end
        UI:PopulateMechanicList()
        if not hidden then
            UI:RevealAssignment(targetTrialKey, {custom = saved})
        end
        local organizer = TP.CustomAssignmentManagerWindow
        if organizer and organizer.refresh then organizer.refresh() end
    end, UI, "editorSaveButton")
    editor.cancelButton = createButton(editor, "Cancel", 544, CHILD_WINDOW_FOOTER_Y, 78, CHILD_WINDOW_FOOTER_HEIGHT, function()
        hideAssignmentTrialMenu(editor)
        hideChildWindow(editor)
        if returnWindow then showChildWindow(returnWindow) end
    end, UI, "editorCancelButton")
    table.insert(editor.controls, editor.addButton)
    table.insert(editor.controls, editor.saveButton)
    table.insert(editor.controls, editor.cancelButton)
    editor.baseControls = {}
    for _, control in ipairs(editor.controls) do
        table.insert(editor.baseControls, control)
    end
    rebuildRows(true, {offset = 0, anchors = {}})

    if editor.titleEdit and editor.titleEdit.TakeFocus then
        editor.titleEdit:TakeFocus()
    end
end

local function openTransferWindow(mode, exportText, trialKey, toggleSameMode, returnWindow, limitedToLegacy)
    local transfer = TP.CustomTransferWindow
    if toggleSameMode and transfer and not transfer:IsHidden() and transfer.mode == mode then
        hideChildWindow(transfer)
        return
    end
    if not transfer then
        transfer = TP.UI:CreateChildWindow("TrialPositionsCustomTransferWindow")
        TP.CustomTransferWindow = transfer
        if TP.UI and TP.UI.RegisterScalableMenu then TP.UI:RegisterScalableMenu(transfer) end
    end
    releaseWindowEditFocus(transfer)
    for _, control in ipairs(transfer.controls or {}) do
        if control and control.SetHidden then control:SetHidden(true) end
    end
    transfer.controls = {}
    TP.UI:BeginListControlReuse()
    transfer.mode = mode
    prepareStandardChildWindow(transfer,
        mode == "export" and "EXPORT CUSTOM ASSIGNMENTS" or "IMPORT CUSTOM ASSIGNMENTS")
    applySavedWindowOpacity(transfer)
    showChildWindow(transfer)
    local palette = TP.UI:GetPalette()
    local instruction = mode == "export"
        and "The code is selected. Press Ctrl+C to copy it, then close this window."
        or "Imports are all-or-nothing. Older codes use General."
    if mode == "export" and limitedToLegacy then
        instruction = "Too large with categories. Legacy code only. Export smaller batches to keep categories."
    elseif mode == "export" and (exportText or ""):find("BUNDLE;3", 1, true) then
        instruction = "Includes categories. Use Legacy code for older versions. Ctrl+C to copy."
    end
    local instructionLabel = createLabel(transfer, instruction, CHILD_WINDOW_MARGIN, 46, CHILD_WINDOW_CONTENT_WIDTH, 20,
        "ZoFontGameSmall", palette.text, nil, TP.UI, "transferInstructionLabel")
    table.insert(transfer.controls, instructionLabel)

    local limits = TP.TPA_TRANSFER_LIMITS or {
        maxChars = 28000, importEditMaxChars = 28001,
        estimatedAssignmentsMin = 90, estimatedAssignmentsMax = 150,
    }
    local limitInfo = createLabel(transfer,
        "ESO EditControl: approx. 30,000 characters · TrialPositions safe limit: "
            .. formatTransferNumber(limits.maxChars) .. " per code",
        CHILD_WINDOW_MARGIN, 67, CHILD_WINDOW_CONTENT_WIDTH, 17,
        "ZoFontGameSmall", palette.section, nil, TP.UI, "transferLimitInfoLabel")
    table.insert(transfer.controls, limitInfo)
    local estimateInfo = createLabel(transfer,
        "Approx. " .. tostring(limits.estimatedAssignmentsMin) .. "–"
            .. tostring(limits.estimatedAssignmentsMax)
            .. " typical custom assignments; capacity varies with positions and category names.",
        CHILD_WINDOW_MARGIN, 84, CHILD_WINDOW_CONTENT_WIDTH, 17,
        "ZoFontGameSmall", palette.section, nil, TP.UI, "transferEstimateInfoLabel")
    table.insert(transfer.controls, estimateInfo)
    local sizeLabel = createLabel(transfer, "", CHILD_WINDOW_MARGIN, 102, CHILD_WINDOW_CONTENT_WIDTH, 18,
        "ZoFontGameSmall", palette.section, nil, TP.UI, "transferSizeLabel")
    table.insert(transfer.controls, sizeLabel)

    local editBackdrop = TP.UI:AcquireListControl(transfer, CT_BACKDROP, "transferEditBackdrop")
    editBackdrop:SetAnchor(TOPLEFT, transfer, TOPLEFT, CHILD_WINDOW_MARGIN, CHILD_WINDOW_TRANSFER_EDIT_TOP)
    editBackdrop:SetDimensions(CHILD_WINDOW_CONTENT_WIDTH, CHILD_WINDOW_TRANSFER_EDIT_HEIGHT)
    editBackdrop:SetEdgeTexture(nil, 1, 1, 1)
    table.insert(transfer.controls, editBackdrop)

    local edit = TP.UI:AcquireListControl(transfer, CT_EDITBOX, "transferEditBox")
    edit:SetHandler("OnTextChanged", nil)
    edit:SetAnchor(TOPLEFT, transfer, TOPLEFT, CHILD_WINDOW_MARGIN + 5, CHILD_WINDOW_TRANSFER_EDIT_TOP + 4)
    edit:SetDimensions(CHILD_WINDOW_CONTENT_WIDTH - 10, CHILD_WINDOW_TRANSFER_EDIT_HEIGHT - 8)
    edit:SetFont(customPlainFont("ZoFontGame"))

    edit:SetMaxInputChars(mode == "import" and limits.importEditMaxChars or limits.maxChars)
    edit:SetMultiLine(true)
    if edit.SetNewLineEnabled then edit:SetNewLineEnabled(true) end
    edit:SetMouseEnabled(true)
    edit.tpKeyboardAllowed = true
    edit:SetKeyboardEnabled(false)
    edit:SetEditEnabled(true)
    if edit.SetCopyEnabled then edit:SetCopyEnabled(true) end
    edit:SetColor(unpack(palette.text))
    if TP.UI.StyleEditableField then TP.UI:StyleEditableField(edit, editBackdrop, palette, true) end
    edit:SetText(exportText or "")
    local importMatchingButton
    local function updateTransferSizeLabel()
        local currentText = edit:GetText() or ""
        local currentLength = #currentText
        local overLimit = currentLength > limits.maxChars
        local modeLabel = mode == "export" and "Export size" or "Import size"
        local status = modeLabel .. ": " .. tostring(currentLength) .. " / "
            .. formatTransferNumber(limits.maxChars) .. " characters"
        if overLimit then
            status = status .. (mode == "import"
                and " · This code is too large to import"
                or " · This export is too large")
        end
        sizeLabel:SetText(status)
        sizeLabel:SetColor(unpack(overLimit and (palette.activeText or palette.section) or palette.section))
        if importMatchingButton then
            local hasInput = #TP.TrimText(currentText, limits.maxChars) > 0
            setCustomButtonEnabled(importMatchingButton, hasInput and not overLimit, palette)
        end
    end
    if mode == "import" then
        edit:SetHandler("OnTextChanged", updateTransferSizeLabel)
    end
    updateTransferSizeLabel()
    edit:SetHandler("OnMouseDown", function(control)
        if control.TakeFocus then control:TakeFocus() end
    end)
    setChildWindowEscapeHandler(edit, transfer)
    transfer.edit = edit
    table.insert(transfer.controls, edit)

    if mode == "export" then
        local categorized = (exportText or ""):find("BUNDLE;3", 1, true) ~= nil
        if categorized then
            local legacy, alternate = false, nil
            local toggle
            toggle = createButton(transfer, "Legacy code", 18, CHILD_WINDOW_FOOTER_Y, 156,
                CHILD_WINDOW_FOOTER_HEIGHT, function()
                    if not alternate then
                        local reason
                        alternate, reason = TP.ExportLegacyAssignmentCode(exportText)
                        if not alternate then TP.NotifyTransferIssue(reason); return end
                    end
                    legacy = not legacy
                    edit:SetText(legacy and alternate or exportText)
                    instructionLabel:SetText(legacy and "Legacy code imports into General. Ctrl+C to copy."
                        or "Includes categories. Use Legacy code for older versions. Ctrl+C to copy.")
                    toggle.label:SetText(legacy and "With categories" or "Legacy code")
                    updateTransferSizeLabel()
                    if edit.TakeFocus then edit:TakeFocus() end
                    if edit.SelectAll then edit:SelectAll() end
                end, TP.UI, "transferLegacyToggle")
            table.insert(transfer.controls, toggle)
        end
        local selectAllButton = createButton(transfer, "Select all", 430, CHILD_WINDOW_FOOTER_Y, 104, CHILD_WINDOW_FOOTER_HEIGHT, function()
            if edit.TakeFocus then edit:TakeFocus() end
            if edit.SelectAll then edit:SelectAll() end
        end, TP.UI, "transferSelectAllButton")
        local closeButton = createButton(transfer, returnWindow and "Back" or "Close", 544, CHILD_WINDOW_FOOTER_Y, 78, CHILD_WINDOW_FOOTER_HEIGHT, function()
            hideChildWindow(transfer)
            if returnWindow then showChildWindow(returnWindow) end
        end, TP.UI, "transferCloseButton")
        table.insert(transfer.controls, selectAllButton)
        table.insert(transfer.controls, closeButton)
        if edit.TakeFocus then edit:TakeFocus() end
        if edit.SelectAll then edit:SelectAll() end
    else
        local function focusImportedTrial(destinationTrialKey)
            local UI = TP.UI
            if not UI then return end
            TP.lastMechanicShown, TP.lastCustomMechanicShown = nil, nil
            UI.assignmentsManuallyCollapsed = true
            local kind, value = splitTrialKey(destinationTrialKey)
            if kind == "nonTrials" then
                UI.activeTab = "builtIn"
                UI.myAssignmentsTrialKey = NON_TRIALS_KEY
                TP.SV.myAssignmentsTrialKey = NON_TRIALS_KEY
                UI.nonTrialsLastMechanicId = nil
                UI.customLastMechanicId = nil
                UI.zoneSelectionSource = "manual"
            elseif kind == "zone" then
                UI.myAssignmentsTrialKey = destinationTrialKey
                TP.SV.myAssignmentsTrialKey = destinationTrialKey
                UI.selectedZoneId = value
                UI.zoneSelectionSource = "manual"
                UI.activeTab = "builtIn"
                UI.customLastMechanicId = nil
            end
        end

        importMatchingButton = createButton(transfer, "Import", 442, CHILD_WINDOW_FOOTER_Y, 92, CHILD_WINDOW_FOOTER_HEIGHT, function()
            local ok, result, destinationTrialKey, destinationTrialName, trialCount, firstId = TP.ImportCustomMechanics(edit:GetText())
            if not ok then
                TP.NotifyTransferIssue(result)
                return
            end
            focusImportedTrial(destinationTrialKey)
            hideChildWindow(transfer)
            TP.UI:PopulateMechanicList()
            if firstId then TP.UI:RevealAssignment(destinationTrialKey, {custom = {id = firstId}}) end
            if (tonumber(trialCount) or 1) > 1 then
                TP.NotifySuccess(formatCount(result, "custom assignment", "custom assignments")
                    .. " imported into " .. formatCount(trialCount, "group", "groups") .. ".")
            else
                TP.NotifySuccess(formatCount(result, "custom assignment", "custom assignments")
                    .. " imported into " .. tostring(destinationTrialName) .. ".")
            end
        end, TP.UI, "transferImportButton")
        local cancelButton = createButton(transfer, "Cancel", 544, CHILD_WINDOW_FOOTER_Y, 78, CHILD_WINDOW_FOOTER_HEIGHT, function()
            hideChildWindow(transfer)
        end, TP.UI, "transferCancelButton")
        table.insert(transfer.controls, importMatchingButton)
        table.insert(transfer.controls, cancelButton)
        updateTransferSizeLabel()
    end

    if mode == "import" and edit.TakeFocus then
        edit:TakeFocus()
    end
end

TP.Custom.Dialogs = {
    createEditBox = createEditBox,
    formatCount = formatCount,
    formatTransferNumber = formatTransferNumber,
    createLabel = createLabel,
    showChildWindow = showChildWindow,
    hideChildWindow = hideChildWindow,
    setCustomButtonEnabled = setCustomButtonEnabled,
    createButton = createButton,
    createSelectionToolbarButtons = createSelectionToolbarButtons,
    applySavedWindowOpacity = applySavedWindowOpacity,
    prepareStandardChildWindow = prepareStandardChildWindow,
    refreshButtonBasePalette = refreshButtonBasePalette,
    ensureDialogScrollContainer = ensureDialogScrollContainer,
    getAssignmentTrialOptions = getAssignmentTrialOptions,
    hideAssignmentTrialMenu = hideAssignmentTrialMenu,
    openMechanicEditor = openMechanicEditor,
    openTransferWindow = openTransferWindow,
    CHILD_WINDOW_WIDTH = CHILD_WINDOW_WIDTH,
    CHILD_WINDOW_HEIGHT = CHILD_WINDOW_HEIGHT,
    CHILD_WINDOW_MARGIN = CHILD_WINDOW_MARGIN,
    CHILD_WINDOW_CONTENT_WIDTH = CHILD_WINDOW_CONTENT_WIDTH,
    CHILD_WINDOW_LIST_TOP = CHILD_WINDOW_LIST_TOP,
    CHILD_WINDOW_FOOTER_Y = CHILD_WINDOW_FOOTER_Y,
    CHILD_WINDOW_FOOTER_HEIGHT = CHILD_WINDOW_FOOTER_HEIGHT,
    CHILD_WINDOW_CONTENT_BOTTOM = CHILD_WINDOW_CONTENT_BOTTOM,
    CHILD_WINDOW_LIST_HEIGHT = CHILD_WINDOW_LIST_HEIGHT,
    CHILD_WINDOW_EDITOR_LIST_TOP = CHILD_WINDOW_EDITOR_LIST_TOP,
    CHILD_WINDOW_EDITOR_LIST_HEIGHT = CHILD_WINDOW_EDITOR_LIST_HEIGHT,
    CHILD_WINDOW_TRANSFER_EDIT_TOP = CHILD_WINDOW_TRANSFER_EDIT_TOP,
    CHILD_WINDOW_TRANSFER_EDIT_HEIGHT = CHILD_WINDOW_TRANSFER_EDIT_HEIGHT,
    CREATE_PANEL_LAYOUT = CREATE_PANEL_LAYOUT,
}
