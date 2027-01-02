-- Presentation adapter for the shared assignment layout model.
local TP = TrialPositions
local UI = TP.UI

function UI:AssignmentList(key)
    local groups = TP.AssignmentLayout.Groups(key)
    local rows = {}
    for _, g in ipairs(groups) do
        local first = true
        for _, item in ipairs(g) do
            if not item.hidden then
                if first then
                    if not g.hideTitle then
                        rows[#rows + 1] = {heading = g.name}
                    elseif #rows > 0 then
                        item.sectionGap = true
                    end
                    first = false
                end
                rows[#rows + 1] = item
            end
        end
    end
    return rows
end

-- Follow an item moved to another section, even when its title is virtualized.
function UI:RevealAssignment(key, item)
    if self.myAssignmentsTrialKey ~= key or not self.scrollArea then return end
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
    local ok, item, hidden = TP.AssignmentLayout.Organize(key, id, action, value)
    if ok and hidden and key == self.myAssignmentsTrialKey then
        if item.custom and self:GetSelectedCustomMechanicId(key) == item.custom.id then
            if key == TP.NON_TRIALS_KEY then self.nonTrialsLastMechanicId = nil
            else self.customLastMechanicId = nil end
            TP.lastCustomMechanicShown = nil
            self.assignmentsManuallyCollapsed = true
        elseif item.builtin and TP.lastMechanicShown == item.builtin then
            TP.lastMechanicShown = nil
            self.assignmentsManuallyCollapsed = true
        end
    end
    return ok
end

function UI:EditHeading(key, action, index, value)
    return TP.AssignmentLayout.EditHeading(key, action, index, value)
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
        entries[#entries + 1] = {label = name, selected = name == selected,
            callback = function() callback(name) end}
    end
    if start + 10 <= #groups then page("Next", start + 10) end
    self:ShowThemedMenu(anchor, entries, {parentWindow = parent, width = math.max(320, anchor:GetWidth()), placement = "dropdown"})
end
