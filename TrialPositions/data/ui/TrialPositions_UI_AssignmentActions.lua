-- TrialPositions_UI_AssignmentActions.lua
-- Shared assignment header buttons and tooltip lifecycle.

local TP = TrialPositions
local UI = TP.UI
local getThemedFont = TP.GetThemedFont

local ASSIGNMENT_CHAT_TOOLTIP_WIDTH = 236
local ASSIGNMENT_CHAT_TOOLTIP_HEIGHT = 28

function UI:HideAssignmentChatTooltip()
    self.assignmentChatTooltipOpen = false
    self.assignmentChatTooltipAnchor = nil
    if self.assignmentChatTooltip then
        self.assignmentChatTooltip:SetHidden(true)
    end
end

function UI:EnsureAssignmentChatTooltip()
    if self.assignmentChatTooltip then return self.assignmentChatTooltip end

    local tooltip = WINDOW_MANAGER:CreateTopLevelWindow("TrialPositionsAssignmentChatTooltip")
    tooltip:SetDimensions(ASSIGNMENT_CHAT_TOOLTIP_WIDTH, ASSIGNMENT_CHAT_TOOLTIP_HEIGHT)
    tooltip:SetHidden(true)
    tooltip:SetMovable(false)
    tooltip:SetMouseEnabled(false)
    tooltip:SetClampedToScreen(true)
    if tooltip.SetDrawTier and DT_MEDIUM then tooltip:SetDrawTier(DT_MEDIUM) end
    if tooltip.SetDrawLayer and DL_OVERLAY then tooltip:SetDrawLayer(DL_OVERLAY) end
    if tooltip.SetDrawLevel then tooltip:SetDrawLevel(9400) end

    local background = WINDOW_MANAGER:CreateControl(nil, tooltip, CT_BACKDROP)
    background:SetAnchorFill(tooltip)
    background:SetEdgeTexture(nil, 1, 1, 1)
    background:SetDrawLevel(0)
    background:SetMouseEnabled(false)

    local icon = WINDOW_MANAGER:CreateControl(nil, tooltip, CT_TEXTURE)
    icon:SetDimensions(12, 12)
    icon:SetAnchor(LEFT, tooltip, LEFT, 9, 0)
    icon:SetTexture("TrialPositions/data/textures/assignment_send.dds")
    icon:SetDrawLevel(2)
    icon:SetMouseEnabled(false)

    local label = WINDOW_MANAGER:CreateControl(nil, tooltip, CT_LABEL)
    label:SetAnchor(TOPLEFT, tooltip, TOPLEFT, 28, 0)
    label:SetAnchor(BOTTOMRIGHT, tooltip, BOTTOMRIGHT, -8, 0)
    label:SetFont(getThemedFont("MEDIUM_FONT", 12))
    label:SetText("Prepare assignments in group chat")
    label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetColor(1, 1, 1, 1)
    label:SetDrawLevel(3)
    label:SetMouseEnabled(false)

    tooltip.bg = background
    tooltip.icon = icon
    tooltip.label = label
    self.assignmentChatTooltip = tooltip
    self:RegisterScalableMenu(tooltip)

    local fragment = ZO_HUDFadeSceneFragment:New(tooltip, nil, 0)
    fragment:SetConditional(function()
        local action = self.assignmentChatTooltipAnchor
        return self.assignmentChatTooltipOpen == true
            and self:ShouldShow()
            and self.window and not self.window:IsControlHidden()
            and action and not action:IsHidden()
    end)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    self.assignmentChatTooltipFragment = fragment
    return tooltip
end

function UI:ShowAssignmentChatTooltip(anchorControl, palette)
    if not anchorControl then return end
    local tooltip = self:EnsureAssignmentChatTooltip()
    local p = palette or self:GetPalette()
    local width = anchorControl.tpTooltipWidth or ASSIGNMENT_CHAT_TOOLTIP_WIDTH
    local height = anchorControl.tpTooltipHeight or ASSIGNMENT_CHAT_TOOLTIP_HEIGHT
    tooltip:SetDimensions(width, height)

    self:SetBackdropPalette(tooltip.bg, p.header, p.headerEdge)
    tooltip.icon:SetTexture(anchorControl.tpTooltipIcon or "TrialPositions/data/textures/assignment_send.dds")
    tooltip.label:SetText(anchorControl.tpTooltipText or "Prepare assignments in group chat")
    tooltip.icon:SetColor(self:GetReadableIconColor(
        p.header, p.text or p.title or p.accent))
    if tooltip.icon.SetAlpha then tooltip.icon:SetAlpha(1) end
    tooltip.label:SetFont(getThemedFont("MEDIUM_FONT", 12))
    tooltip.label:SetColor(unpack(p.text or p.title))
    tooltip:SetAlpha(self:GetWindowRootAlpha())

    local rootLeft = (GuiRoot.GetLeft and GuiRoot:GetLeft()) or 0
    local rootTop = (GuiRoot.GetTop and GuiRoot:GetTop()) or 0
    local rootWidth = (GuiRoot.GetWidth and GuiRoot:GetWidth()) or 1920
    local rootHeight = (GuiRoot.GetHeight and GuiRoot:GetHeight()) or 1080
    local rootRight = rootLeft + rootWidth
    local rootBottom = rootTop + rootHeight
    local panelLeft = (self.window and self.window.GetLeft and self.window:GetLeft()) or (rootLeft + 20)
    local panelRight = (self.window and self.window.GetRight and self.window:GetRight()) or (panelLeft + 280)
    local panelTop = (self.window and self.window.GetTop and self.window:GetTop()) or (rootTop + 20)
    local scale = self:GetMenuScalePercent() / 100
    local scaledWidth = width * scale
    local scaledHeight = height * scale
    local gap = 7
    local screenPadding = 4

    local x = panelRight + gap
    if x + scaledWidth > rootRight - screenPadding then
        x = panelLeft - scaledWidth - gap
    end

    if x < rootLeft + screenPadding then
        x = rootRight - scaledWidth - screenPadding
    end
    x = math.max(rootLeft + screenPadding, math.min(x, rootRight - scaledWidth - screenPadding))

    local y = panelTop + 4
    y = math.max(rootTop + screenPadding, math.min(y, rootBottom - scaledHeight - screenPadding))

    tooltip:ClearAnchors()
    tooltip:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x - rootLeft, y - rootTop)
    if not self:CanShowTransientPopup(self.window) then return end
    self.assignmentChatTooltipAnchor = anchorControl
    self.assignmentChatTooltipOpen = true
    tooltip:SetHidden(false)
    if tooltip.BringToTop then tooltip:BringToTop() end
end

function UI:HideAssignmentChatAction()
    self:HideAssignmentChatTooltip()
    if self.assignmentChatAction then self.assignmentChatAction:SetHidden(true) end
    if self.assignmentShuffleAction then self.assignmentShuffleAction:SetHidden(true) end
end

local function applyHeaderAppearance(action, hovered)
    local palette = action.tpBinding.palette
    local self = action.tpBinding.self
    local defaultSurface = palette.typography == "light"
        and (palette.activeRow or palette.header or palette.row)
        or palette.row

    local surface = hovered and palette.hoverRow or defaultSurface
    local edge = hovered and palette.hoverEdge or palette.activeEdge
    local preferredIconColor = hovered
        and (palette.hoverText or palette.text)
        or (palette.text or palette.activeText or palette.accent)
    action.background:SetCenterColor(unpack(surface))
    action.background:SetEdgeColor(unpack(edge))
    action.icon:SetColor(self:GetReadableIconColor(surface, preferredIconColor))
    if action.icon.SetAlpha then action.icon:SetAlpha(1) end
end

local function onHeaderMouseEnter(control)
    local row = control.tpBinding
    local action, palette, self = row.action, row.palette, row.self
    applyHeaderAppearance(action, true)
    self:ShowAssignmentChatTooltip(action, palette)
end

local function onHeaderMouseExit(control)
    local row = control.tpBinding
    local self = row.self
    applyHeaderAppearance(control, false)
    self:HideAssignmentChatTooltip()
end

local function onHeaderMouseUp(control, mouseButton, upInside)
    local row = control.tpBinding
    local self, allowRightClick, callback = row.self, row.allowRightClick, row.callback
    if not upInside then return end
    local isLeftClick = mouseButton == MOUSE_BUTTON_INDEX_LEFT
    local isAllowedRightClick = allowRightClick == true
        and mouseButton == MOUSE_BUTTON_INDEX_RIGHT
    if isLeftClick or isAllowedRightClick then
        self:HideAssignmentChatTooltip()

        if isAllowedRightClick then
            PlaySound("Click")
        end
        callback(mouseButton)
    end
end

function UI:ShowAssignmentHeaderAction(actionKey, anchorControl, callback, palette,
    texturePath, tooltipText, rightOffset, allowRightClick, tooltipWidth, tooltipHeight)
    if not anchorControl or not callback or not palette or not self.container then return end

    local action = self[actionKey]
    if not action then

        action = WINDOW_MANAGER:CreateControl(nil, anchorControl, CT_BUTTON)
        action:SetDimensions(26, 24)
        action:SetMouseEnabled(true)
        action:SetDrawLevel(6)
        if action.SetClickSound then action:SetClickSound("Click") end

        local background = WINDOW_MANAGER:CreateControl(nil, action, CT_BACKDROP)
        background:SetAnchorFill(action)
        background:SetEdgeTexture(nil, 1, 1, 1)
        background:SetDrawLevel(7)
        background:SetMouseEnabled(false)

        local icon = WINDOW_MANAGER:CreateControl(nil, action, CT_TEXTURE)
        icon:SetDimensions(14, 14)
        icon:SetAnchor(CENTER, action, CENTER, 0, 0)
        icon:SetDrawLevel(8)
        icon:SetMouseEnabled(false)

        action.background = background
        action.icon = icon
        self[actionKey] = action
    end

    if action.GetParent and action:GetParent() ~= anchorControl and action.SetParent then
        action:SetParent(anchorControl)
    end
    action:SetDrawLevel(6)
    action.background:SetDrawLevel(7)
    action.icon:SetDrawLevel(8)
    action:ClearAnchors()
    action:SetAnchor(RIGHT, anchorControl, RIGHT, rightOffset, 0)
    action:SetDimensions(26, 24)
    action:SetMouseEnabled(true)
    action.icon:SetHidden(false)
    action.icon:SetTexture(texturePath)
    action.tpTooltipIcon = texturePath
    action.tpTooltipText = tooltipText
    action.tpTooltipWidth = tooltipWidth
    action.tpTooltipHeight = tooltipHeight

    local binding = action.tpBinding
    if not binding then
        binding = {}
        action.tpBinding = binding
        action:SetHandler("OnMouseEnter", onHeaderMouseEnter)
        action:SetHandler("OnMouseExit", onHeaderMouseExit)
        action:SetHandler("OnMouseUp", onHeaderMouseUp)
    end
    binding.action = action
    binding.palette = palette
    binding.self = self
    binding.allowRightClick = allowRightClick
    binding.callback = callback
    applyHeaderAppearance(action, false)
    action:SetHidden(false)
end

function UI:ShowsSendButton()
    return not TP.SV or TP.SV.showAssignmentChatButton ~= false
end

function UI:AssignmentTitleRightInset()
    return self:ShowsSendButton() and -68 or -38
end

function UI:ShowAssignmentChatAction(anchorControl, callback, palette)
    if not self:ShowsSendButton() then
        if self.assignmentChatAction then self.assignmentChatAction:SetHidden(true) end
        return
    end
    self:ShowAssignmentHeaderAction("assignmentChatAction", anchorControl, callback, palette,
        "TrialPositions/data/textures/assignment_send.dds",
        "Prepare assignments in group chat", -4)
end

function UI:ShowAssignmentShuffleAction(anchorControl, callback, palette)
    self:ShowAssignmentHeaderAction("assignmentShuffleAction", anchorControl, function(mouseButton)
        -- Manual shuffles must use a fresh roster even if an event was missed.
        TP.InvalidateGroupSnapshot()
        callback(mouseButton)
    end, palette,
        "TrialPositions/data/textures/assignment_shuffle.dds",
        "Left-click: Shuffle unlocked\nRight-click: Reset & shuffle all", self:ShowsSendButton() and -34 or -4, true, 284, 42)
end

