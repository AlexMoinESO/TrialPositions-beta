local TP = TrialPositions
-- Saved assignment organization, independent of presentation and player slots.
local function canonicalHeading(key, name)
    if type(name) ~= "string" then return name end
    local lower = string.lower(name)
    if lower == "general" then return "General" end
    return TP.CanonicalEncounterName(TP.GetCustomTrialZoneId(key), name)
end

local canonicalizedPreferences = {}
local function preferences(key)
    local sv = TP.SV
    if type(sv.assignmentLists) ~= "table" then sv.assignmentLists = {} end
    local prefs = sv.assignmentLists[key]
    if type(prefs) ~= "table" then
        prefs = {}
        sv.assignmentLists[key] = prefs
    end
    for _, field in ipairs({"order", "groups", "hidden", "extra", "hiddenTitles", "titleOrder"}) do
        if type(prefs[field]) ~= "table" then prefs[field] = {} end
    end
    -- All layout writers use canonical names. Migrate once per loaded preference table.
    if canonicalizedPreferences[key] == prefs then return prefs end
    canonicalizedPreferences[key] = prefs
    -- Canonicalize aliases from earlier layouts or user-created copies of a new default.
    for id, name in pairs(prefs.groups) do prefs.groups[id] = canonicalHeading(key, name) end
    for i, name in ipairs(prefs.titleOrder) do prefs.titleOrder[i] = canonicalHeading(key, name) end
    local renamed = {}
    for name in pairs(prefs.hiddenTitles) do
        local target = canonicalHeading(key, name)
        if target ~= name then renamed[#renamed + 1] = name end
    end
    table.sort(renamed)
    for _, name in ipairs(renamed) do
        local target = canonicalHeading(key, name)
        if prefs.hiddenTitles[target] == nil then prefs.hiddenTitles[target] = prefs.hiddenTitles[name] end
        prefs.hiddenTitles[name] = nil
    end
    local zone = TP.GetCustomTrialZoneId(key)
    local trial = TP.GetTrialData(zone)
    local names = {}
    for _, name in ipairs(trial and trial.encounters or {}) do names[name] = true end
    for i = #prefs.extra, 1, -1 do
        local name = prefs.extra[i]
        if type(name) == "string" and (names[TP.CanonicalEncounterName(zone, name)] or string.lower(name) == "general") then
            table.remove(prefs.extra, i)
        end
    end
    return prefs
end

local function build(key)
    local zone = TP.GetCustomTrialZoneId(key)
    local prefs = preferences(key)
    local groups, byName = {}, {}
    local trial = TP.GetTrialData(zone)
    local encounters = trial and trial.encounters or {}
    local function group(name)
        local g = {name = name}
        groups[#groups + 1], byName[name] = g, g
        return g
    end
    for _, name in ipairs(encounters) do group(name) end
    for _, name in ipairs(prefs.extra) do
        if TP.NormalizeAssignmentHeading(name) == name and type(name) == "string"
            and not byName[name] and name ~= "General" then
            group(name).isCustom = true
        end
    end
    local general = group("General")
    local ordered, used = {}, {}
    local function include(name)
        if byName[name] and not used[name] then
            ordered[#ordered + 1] = byName[name]
            used[name] = true
        end
    end
    include("General")
    for _, name in ipairs(prefs.titleOrder) do include(name) end
    -- Add new default encounters before the next existing encounter without undoing a player's order.
    for i, name in ipairs(encounters) do
        if not used[name] then
            local insertAt
            for j = i + 1, #encounters do
                if used[encounters[j]] then
                    for index, existing in ipairs(ordered) do
                        if existing.name == encounters[j] then insertAt = index; break end
                    end
                    break
                end
            end
            if insertAt then
                table.insert(ordered, insertAt, byName[name])
                used[name] = true
            else
                include(name)
            end
        end
    end
    for _, g in ipairs(groups) do include(g.name) end
    groups = ordered
    -- Retain the SavedVariables key used by older releases. A hidden heading
    -- now hides its entire group without overwriting individual visibility.
    for _, g in ipairs(groups) do g.hidden = prefs.hiddenTitles[g.name] == true end
    local items, natural = {}, {}
    local function register(id, title, builtin, custom)
        items[id] = {id = id, title = title, builtin = builtin, custom = custom}
        natural[#natural + 1] = id
    end
    for _, name in ipairs(TP.GetMechanicOrder(zone) or {}) do
        local def = TP.GetMechanicDefinition(zone, name)
        register("b:" .. name, def.displayName or name, name)
    end
    for _, m in ipairs(TP.GetCustomMechanics(key)) do
        register("c:" .. tostring(m.id), m.title or "Untitled", nil, m)
    end
    local function append(id)
        local item = items[id]
        if not item then return end
        items[id] = nil
        local target = prefs.groups[id]
        if target == nil then
            local definition = item.builtin and TP.GetMechanicDefinition(zone, item.builtin)
            target = definition and definition.category
            -- Only use explicit legacy boss names. Titles can describe any strategy.
            if item.custom and type(item.custom.boss) == "string" then
                local lower = zo_strlower or string.lower
                local old = lower(canonicalHeading(key, item.custom.boss:match("^%s*(.-)%s*$")))
                for _, candidate in ipairs(groups) do
                    if lower(candidate.name) == old then
                        target = candidate.name
                        prefs.groups[id] = target
                        break
                    end
                end
            end
        end
        local g = byName[target] or general
        g[#g + 1] = item
        item.groupName = g.name
        item.hidden = prefs.hidden[id] == true
        item.headingHidden = g.hidden
        item.effectiveHidden = item.hidden or item.headingHidden
    end
    for _, id in ipairs(prefs.order) do append(id) end
    for _, id in ipairs(natural) do append(id) end
    return groups, prefs
end

local function saveOrder(groups, prefs)
    local order = {}
    for _, g in ipairs(groups) do
        for _, item in ipairs(g) do order[#order + 1] = item.id end
    end
    prefs.order = order
end

-- Refresh from saved IDs so recycled rows cannot target another assignment.
local function organizeAssignment(key, id, action, value)
    local groups, prefs = build(key)
    for groupIndex, group in ipairs(groups) do
        for i, item in ipairs(group) do
            if item.id == id then
                if action == "toggle" then
                    prefs.hidden[id] = not item.hidden or nil
                    return true, item, prefs.hidden[id] == true
                elseif action == "move" then
                    if value ~= -1 and value ~= 1 then return false end
                    local j = i + value
                    if group[j] then
                        group[i], group[j] = group[j], group[i]
                    else
                        local adjacent = groups[groupIndex + value]
                        if not adjacent then return false end
                        -- Crossing a heading enters the adjacent section, including empty ones.
                        prefs.groups[id] = adjacent.name
                        local moved = table.remove(group, i)
                        if value < 0 then table.insert(adjacent, moved)
                        else table.insert(adjacent, 1, moved) end
                    end
                    saveOrder(groups, prefs)
                elseif action == "assign" then
                    for _, target in ipairs(groups) do
                        if target.name == value and target ~= group then
                            prefs.groups[id] = target.name
                            table.insert(target, table.remove(group, i))
                            saveOrder(groups, prefs)
                            return true
                        end
                    end
                    return false
                else
                    return false
                end
                return true
            end
        end
    end
    return false
end

local function editHeading(key, action, index, value)
    local groups, prefs = build(key)
    local g = groups[index]
    if action == "add" then
        local name = canonicalHeading(key, TP.NormalizeAssignmentHeading(value))
        if not name then return nil, "Enter a plain text heading (up to 32 characters)." end
        local lower = zo_strlower or string.lower
        for _, other in ipairs(groups) do
            if lower(name) == lower(other.name) then return nil, "This heading already exists." end
        end
        prefs.extra[#prefs.extra + 1] = name
        index = #groups + 1
    elseif g and action == "toggle" then
        prefs.hiddenTitles[g.name] = not g.hidden or nil
    elseif g and action == "delete" then
        -- Only user-created headings are removable; General and encounter definitions remain.
        if not g.isCustom or (value ~= nil and value ~= g.name) then return end
        local name, general = g.name, groups[1]
        -- A later Bin restore must not recreate a heading the user deliberately removed.
        local trash = TP.SV.customAssignmentTrash
        for _, entry in ipairs(type(trash) == "table" and trash or {}) do
            if type(entry) == "table" and entry.trialKey == key
                and TP.GetTrashAssignmentHeading(entry) == name then
                local layout = type(entry.layout) == "table" and entry.layout or {}
                layout.heading, layout.index = "General", nil
                entry.layout = layout
            end
        end
        -- Preserve assignment IDs, slots, individual visibility and relative order.
        for _, item in ipairs(g) do
            prefs.groups[item.id] = "General"
            general[#general + 1] = item
        end
        for id, heading in pairs(prefs.groups) do
            if heading == name then prefs.groups[id] = "General" end
        end
        for _, list in ipairs({prefs.extra, prefs.titleOrder}) do
            for i = #list, 1, -1 do
                if list[i] == name then table.remove(list, i) end
            end
        end
        prefs.hiddenTitles[name] = nil
        table.remove(groups, index)
        saveOrder(groups, prefs)
        index = 1
    elseif g and action == "move" then
        if value ~= -1 and value ~= 1 then return end
        local to = index + value
        if index == 1 or to < 2 or to > #groups then return end
        groups[index], groups[to] = groups[to], groups[index]
        prefs.titleOrder = {}
        for i = 2, #groups do prefs.titleOrder[#prefs.titleOrder + 1] = groups[i].name end
        index = to
    else
        return
    end
    return index
end

function TP.NormalizeAssignmentHeading(value)
    if type(value) ~= "string" or #value > 128 or value:find("[|%c]") then return nil end
    local name = value:gsub("%s+", " "):match("^%s*(.-)%s*$")
    if name == "" then return nil end
    local count = TP.UTF8CharacterCount(name)
    if not count or count > 32 then return nil end
    return name
end

function TP.GetAssignmentCategory(key, id)
    local groups = build(key)
    for _, group in ipairs(groups) do
        for index, item in ipairs(group) do
            if item.id == id then return group.name, index, item.hidden, item.headingHidden end
        end
    end
    return "General"
end

function TP.IsAssignmentHidden(key, id)
    local _, _, ownHidden, headingHidden = TP.GetAssignmentCategory(key, id)
    return ownHidden == true or headingHidden == true
end

-- A resolver is scoped to one synchronous operation, never cached across edits.
-- Reuse the same heading index for a batch, including headings created by that batch.
function TP.CreateAssignmentHeadingResolver(key, create)
    local groups, prefs = build(key)
    local lower = zo_strlower or string.lower
    local byName = {}
    for _, group in ipairs(groups) do
        local folded = lower(group.name)
        if not byName[folded] then byName[folded] = group.name end
    end
    return function(name)
        local normalized = canonicalHeading(key, TP.NormalizeAssignmentHeading(name))
        if not normalized then return "General" end
        local folded = lower(normalized)
        if byName[folded] then return byName[folded] end
        if create then
            prefs.extra[#prefs.extra + 1] = normalized
            byName[folded] = normalized
            return normalized
        end
        return "General"
    end
end

function TP.ResolveAssignmentHeading(key, name, create)
    return TP.CreateAssignmentHeadingResolver(key, create)(name)
end

function TP.SetCustomAssignmentCategory(key, id, name, create)
    local resolved = TP.ResolveAssignmentHeading(key, name, create)
    local prefs = preferences(key)
    prefs.groups["c:" .. tostring(id)] = resolved
    return resolved
end

function TP.TakeCustomAssignmentLayout(key, id)
    local name, index, hidden = TP.GetAssignmentCategory(key, "c:" .. id)
    local prefs = preferences(key)
    local rowId = "c:" .. id
    prefs.groups[rowId], prefs.hidden[rowId] = nil, nil
    for i = #prefs.order, 1, -1 do
        if prefs.order[i] == rowId then table.remove(prefs.order, i) end
    end
    return {heading = name, index = index, hidden = hidden}
end

function TP.GetTrashAssignmentHeading(entry)
    if type(entry) ~= "table" or not TP.GetCustomTrialName(entry.trialKey) then return "General" end
    if type(entry.layout) == "table" then
        return canonicalHeading(entry.trialKey, TP.NormalizeAssignmentHeading(entry.layout.heading)) or "General"
    end
    if type(entry.mechanic) ~= "table" then return "General" end
    local prefs = preferences(entry.trialKey)
    local name = prefs.groups["c:" .. tostring(entry.mechanic.id)] or entry.mechanic.boss
    return TP.ResolveAssignmentHeading(entry.trialKey, name, false)
end

function TP.RestoreCustomAssignmentLayout(key, id, layout)
    if type(layout) ~= "table" then return end
    local name = TP.SetCustomAssignmentCategory(key, id, layout.heading, true)
    local groups, prefs = build(key)
    local rowId = "c:" .. id
    prefs.hidden[rowId] = layout.hidden == true or nil
    for _, group in ipairs(groups) do
        if group.name == name then
            for index, item in ipairs(group) do
                if item.id == rowId then
                    local target = math.max(1, math.min(#group, math.floor(tonumber(layout.index) or #group)))
                    table.insert(group, target, table.remove(group, index))
                    saveOrder(groups, prefs)
                    return
                end
            end
        end
    end
end

TP.AssignmentLayout = {
    Groups = function(key) local groups = build(key); return groups end,
    Organize = organizeAssignment,
    EditHeading = editHeading,
}
