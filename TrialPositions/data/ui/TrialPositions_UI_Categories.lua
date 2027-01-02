-- Presentation adapter for the shared assignment layout model.
local TP = TrialPositions
local UI = TP.UI

-- A hidden assignment must no longer be the active roster/preview target.
-- This also covers moves into a hidden heading and a saved hidden heading on reload.
function UI:CollapseHiddenAssignments(key, groups)
    if key ~= self.myAssignmentsTrialKey then return end
    local selectedCustom = self:GetSelectedCustomMechanicId(key)
    local selectedBuiltin = TP.lastMechanicShown
    if not selectedCustom and not selectedBuiltin then return end
    for _, group in ipairs(groups or TP.AssignmentLayout.Groups(key)) do
        for _, item in ipairs(group) do
            if item.effectiveHidden then
                if item.custom and item.custom.id == selectedCustom then
                    if key == TP.NON_TRIALS_KEY then self.nonTrialsLastMechanicId = nil
                    else self.customLastMechanicId = nil end
                    TP.lastCustomMechanicShown = nil
                    self.assignmentsManuallyCollapsed = true
                elseif item.builtin and item.builtin == selectedBuiltin then
                    TP.lastMechanicShown = nil
                    self.assignmentsManuallyCollapsed = true
                end
            end
        end
    end
end

function UI:AssignmentList(key)
    local groups = TP.AssignmentLayout.Groups(key)
    self:CollapseHiddenAssignments(key, groups)
    local rows = {}
    for _, g in ipairs(groups) do
        if not g.hidden then
            local first = true
            for _, item in ipairs(g) do
                if not item.effectiveHidden then
                    if first then
                        rows[#rows + 1] = {heading = g.name}
                        first = false
                    end
                    rows[#rows + 1] = item
                end
            end
        end
    end
    return rows
end

-- Follow an item moved to another section, even when its title is virtualized.
function UI:RevealAssignment(key, item)
    if self.myAssignmentsTrialKey ~= key or not self.scrollArea then return end
    local id = item.builtin and ("b:" .. item.builtin) or ("c:" .. tostring(item.custom.id))
    if TP.IsAssignmentHidden(key, id) then return end
    local anchor = item.builtin and ("builtin-row:" .. TP.GetCustomTrialZoneId(key) .. ":" .. item.builtin)
        or ("custom-row:" .. key .. ":" .. item.custom.id)
    self:RestoreSemanticScrollState(self.scrollViewport, self.scrollArea, self:AssignmentAnchors(),
        {anchors = {{key = anchor, screenDelta = 34}}})
end

function UI:OrganizerGroups(key)
    local groups = TP.AssignmentLayout.Groups(key)
    return groups
end

function UI:OrganizeAssignment(key, id, action, value)
    local ok = TP.AssignmentLayout.Organize(key, id, action, value)
    if ok then self:CollapseHiddenAssignments(key) end
    return ok
end

function UI:EditHeading(key, action, index, value)
    local result, reason = TP.AssignmentLayout.EditHeading(key, action, index, value)
    if result then self:CollapseHiddenAssignments(key) end
    return result, reason
end

function UI:ShowAssignmentHeadingMenu(anchor, parent, key, selected, callback, start)
    local groups = self:OrganizerGroups(key)
    local entries = {}
    start = start or 1
    local function page(label, index)
        entries[#entries + 1] = {label = label, callback = function()
            self:ShowAssignmentHeadingMenu(anchor, parent, key, selected, callback, index)
        end}
    end
    if start > 1 then page("Previous", start - 10) end
    for i = start, math.min(start + 9, #groups) do
        local name = groups[i].name
        local origin = groups[i].isCustom and "[Custom] " or "[Default] "
        local suffix = groups[i].hidden and " (hidden)" or ""
        entries[#entries + 1] = {label = origin .. name .. suffix, selected = name == selected,
            callback = function() callback(name) end}
    end
    if start + 10 <= #groups then page("Next", start + 10) end
    self:ShowThemedMenu(anchor, entries, {parentWindow = parent, width = math.max(320, anchor:GetWidth()), placement = "dropdown"})
end
