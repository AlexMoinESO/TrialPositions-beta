-- TrialPositions_UI_AssignmentDrag.lua
-- Shared drag-and-drop state and dispatch for built-in and custom assignments.

local TP = TrialPositions
local UI = TP.UI

function UI:BeginAssignmentDrag(control, contextKey, kind, zoneId, mechKey, trialKey,
    mechanicId, positionIndex, playerName)
    if type(playerName) ~= "string" or playerName == "@Missing"
        or not control or not contextKey then return false end
    self.assignmentDrag = {
        sourceControl = control,
        contextKey = contextKey,
        kind = kind,
        zoneId = zoneId,
        mechKey = mechKey,
        trialKey = trialKey,
        mechanicId = mechanicId,
        sourceIndex = positionIndex,
        sourceName = playerName,
    }
    return true
end

function UI:TrackAssignmentDragTarget(control, contextKey, positionIndex, palette, baseColor)
    local drag = self.assignmentDrag
    if not drag or drag.contextKey ~= contextKey then return false end

    if drag.targetControl and drag.targetControl ~= control and drag.targetBaseColor then
        drag.targetControl:SetColor(unpack(drag.targetBaseColor))
    end
    if positionIndex == drag.sourceIndex then
        drag.targetControl = nil
        drag.targetIndex = nil
        drag.targetBaseColor = nil
        return false
    end

    drag.targetControl = control
    drag.targetIndex = positionIndex
    drag.targetBaseColor = baseColor
    control:SetColor(unpack(palette.accent or palette.activeMark or palette.hoverText))
    return true
end

function UI:ClearAssignmentDragTarget(control, baseColor)
    local drag = self.assignmentDrag
    if drag and drag.targetControl == control then
        control:SetColor(unpack(baseColor or drag.targetBaseColor or self:GetPalette().text))
        drag.targetControl = nil
        drag.targetIndex = nil
        drag.targetBaseColor = nil
    end
end

function UI:FinishAssignmentDrag(control, mouseButton)
    local drag = self.assignmentDrag
    if not drag or drag.sourceControl ~= control then return false end
    self.assignmentDrag = nil
    if drag.targetControl and drag.targetBaseColor then
        drag.targetControl:SetColor(unpack(drag.targetBaseColor))
    end
    if mouseButton ~= MOUSE_BUTTON_INDEX_LEFT or not drag.targetIndex
        or drag.targetIndex == drag.sourceIndex then
        return false
    end

    if drag.kind == "builtin" then
        TP.MoveBuiltInAssignment(drag.zoneId, drag.mechKey,
            drag.sourceIndex, drag.targetIndex, drag.sourceName)
    elseif drag.kind == "custom" then
        TP.OverrideCustomAssignment(drag.trialKey, drag.mechanicId,
            drag.targetIndex, drag.sourceName, true, true)
    end
    return true
end

function UI:CancelAssignmentDrag()
    local drag = self.assignmentDrag
    if not drag then return end
    if drag.targetControl and drag.targetBaseColor then
        drag.targetControl:SetColor(unpack(drag.targetBaseColor))
    end
    self.assignmentDrag = nil
end

