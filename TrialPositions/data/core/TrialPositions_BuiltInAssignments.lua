-- TrialPositions_BuiltInAssignments.lua
TrialPositions = TrialPositions or {}
local TP = TrialPositions

TP.SV = nil
TP.savedAssignments = nil

local function get_chat_metadata(sections, slotIndex, displayPosition)
    if not sections then return nil, displayPosition end
    for _, section in ipairs(sections) do
        if slotIndex >= (tonumber(section.first) or 1)
            and slotIndex <= (tonumber(section.last) or 0) then
            local chatPosition = displayPosition
            local prefix = section.prefix
            if type(prefix) == "string" and prefix ~= ""
                and string.sub(chatPosition, 1, #prefix) == prefix then
                chatPosition = string.sub(chatPosition, #prefix + 1)
            end
            return section.title, chatPosition
        end
    end
    return nil, displayPosition
end

-- Re-key persisted assignments before any layout migration or UI rendering.
-- Legacy names are migration data only; all runtime lookups use stable IDs.
function TP.MigrateBuiltInAssignments(savedVariables)
    local assignments = savedVariables.savedAssignments
    local layouts = savedVariables.assignmentLists
    for _, trial in ipairs(TP.TRIALS) do
        local rows = assignments[trial.zoneId]
        local prefs = type(layouts) == "table" and layouts["zone:" .. tostring(trial.zoneId)]
        local rowAliases = {}
        for _, mechanic in ipairs(trial.mechanics) do
            for _, oldKey in ipairs(mechanic.legacyKeys) do
                if type(rows) == "table" then
                    if type(rows[mechanic.key]) ~= "table" and type(rows[oldKey]) == "table" then
                        rows[mechanic.key] = rows[oldKey]
                    end
                    rows[oldKey] = nil
                end
                if type(prefs) == "table" then
                    local oldId, newId = "b:" .. oldKey, "b:" .. mechanic.key
                    rowAliases[oldId] = newId
                    for _, field in ipairs({"groups", "hidden"}) do
                        local values = prefs[field]
                        if type(values) == "table" and values[oldId] ~= nil then
                            if values[newId] == nil then values[newId] = values[oldId] end
                            values[oldId] = nil
                        end
                    end
                end
            end
        end
        if type(prefs) == "table" and type(prefs.order) == "table" then
            for i, id in ipairs(prefs.order) do
                if rowAliases[id] then prefs.order[i] = rowAliases[id] end
            end
        end
    end

    local lucent = assignments[TP.ZONE_IDS.LUCENT_CITADEL]
    if type(lucent) == "table" then lucent["Knot (TTHH)"] = nil end
    local sunspire = assignments[TP.ZONE_IDS.SUNSPIRE]
    if type(sunspire) == "table" then sunspire["Head&Wing"] = nil end

    -- Preserve the existing historical slot migrations, now on canonical IDs.
    local layoutVersion = tonumber(savedVariables.assignmentLayoutVersion) or 1
    if layoutVersion < 2 then
        local dreadsail = assignments[TP.ZONE_IDS.DREADSAIL_REEF]
        local rows = type(dreadsail) == "table" and dreadsail[TP.MECHANIC_KEYS.DREADSAIL_INTERRUPTS_HM]
        if type(rows) == "table" then
            for i = 1, 4 do rows[i], rows[i + 4] = rows[i + 4], rows[i] end
        end
    end
    if layoutVersion < 3 then
        local rows = type(sunspire) == "table" and sunspire[TP.MECHANIC_KEYS.LOKKESTIIZ_POSITIONS_HM]
        if type(rows) == "table" then
            for i = 8, 1, -1 do rows[i + 2] = rows[i] end
            rows[1] = TP.NormalizeAssignmentRow({position = "Orange 1"})
            rows[2] = TP.NormalizeAssignmentRow({position = "Orange 2"})
        end
    end
    if layoutVersion < 4 then
        local rows = type(sunspire) == "table" and sunspire[TP.MECHANIC_KEYS.YOLNAHKRIIN_HEAD_WING_HM]
        if type(rows) == "table" then
            for i = 8, 5, -1 do rows[i + 2] = rows[i] end
            for i = 4, 1, -1 do rows[i + 1] = rows[i] end
            rows[1] = TP.NormalizeAssignmentRow({position = "Head"})
            rows[6] = TP.NormalizeAssignmentRow({position = "Wing"})
        end
        savedVariables.assignmentLayoutVersion = 4
    end
end

local function ensureAssignments(zoneId, mechKey, mechPositions)
    if type(TP.savedAssignments) ~= "table" then TP.savedAssignments = {} end
    if type(TP.savedAssignments[zoneId]) ~= "table" then TP.savedAssignments[zoneId] = {} end

    local mechanicDefinition = TP.GetMechanicDefinition(zoneId, mechKey)
    local mechObjects = TP.savedAssignments[zoneId][mechKey]
    if type(mechObjects) ~= "table" then mechObjects = {} end
    for i, pos in ipairs(mechPositions) do
        local section, chatPosition = get_chat_metadata(mechanicDefinition and mechanicDefinition.chatSections, i, pos)
        local row = mechObjects[i]
        if type(row) ~= "table" then row = {}; mechObjects[i] = row end
        TP.NormalizeAssignmentRow(row)
        row.position = pos
        mechObjects[i].section = section
        mechObjects[i].chatPosition = section and chatPosition or nil
    end

    for i = #mechObjects, #mechPositions + 1, -1 do
        mechObjects[i] = nil
    end

    TP.savedAssignments[zoneId][mechKey] = mechObjects
    return mechObjects
end

local function getStoredAssignmentRow(zoneId, mechKey, positionIndex)
    local byZone = TP.savedAssignments
    local byMechanic = type(byZone) == "table" and byZone[zoneId] or nil
    local rows = type(byMechanic) == "table" and byMechanic[mechKey] or nil
    local row = type(rows) == "table" and rows[positionIndex] or nil
    return type(row) == "table" and row or nil
end

local function hasAssignedPlayer(row)
    return type(row) == "table" and type(row.name) == "string"
        and row.name ~= "" and row.name ~= "@Missing"
end

local roleAssignmentCache = {}

local function getSlotRoles(zoneId, mechKey)
    local definition = TP.GetMechanicDefinition(zoneId, mechKey)
    if not definition then return nil end
    local cached = roleAssignmentCache[definition]
    if cached then return cached end
    local roles = {}
    for i in ipairs(definition.positions) do roles[i] = LFG_ROLE_DPS end
    if definition.assignment then
        for role, indexes in pairs(definition.assignment.roleSlots) do
            local roleId = TP.AssignmentRoleId(role)
            for _, index in ipairs(indexes) do roles[index] = roleId end
        end
    end
    roleAssignmentCache[definition] = roles
    return roles
end

function TP.GetRequiredRoleForPosition(zoneId, mechKey, positionIndex)
    local roles = getSlotRoles(zoneId, mechKey)
    return roles and roles[positionIndex] or LFG_ROLE_DPS
end

local function saveAssignments(zoneId, mechKey, rows)
    TP.savedAssignments[zoneId][mechKey] = rows
    if TP.SV then TP.SV.savedAssignments = TP.savedAssignments end
end

local function getRows(zoneId, mechKey)
    local positions = TP.GetMechanicPositions(zoneId, mechKey)
    if not positions then return nil end
    return ensureAssignments(zoneId, mechKey, positions)
end

local function refreshUI()
    if TP.UI and TP.UI.PopulateMechanicList then TP.UI:PopulateMechanicList() end
end

local function assignMechanic(zoneId, mechKey, options)
    local roles = getSlotRoles(zoneId, mechKey)
    if not roles then return nil end
    local rows = getRows(zoneId, mechKey)
    local snapshot = GetGroupSize() > 0 and TP.GetGroupSnapshot() or nil
    local _, duplicates = TP.AssignRosterSlots(rows, roles, snapshot, options)
    saveAssignments(zoneId, mechKey, rows)
    if duplicates and not TP.GetMechanicAssignment(zoneId, mechKey) then
        TP.NotifySuccess("TrialPositions found and fixed duplicate saved assignments automatically.")
    end
    return rows
end

function TP.AssignRoleAssignedMechanic(zoneId, mechKey, silent, deferUI)
    local rows = assignMechanic(zoneId, mechKey, {keepLocks = true})
    if not rows then return nil end
    if not silent then TP.lastMechanicShown = mechKey end
    if not deferUI then refreshUI() end
    if not silent then TP.PrintCurrentAssignments(zoneId, mechKey) end
    return rows
end

function TP.ShuffleRoleAssignedMechanic(zoneId, mechKey, keepOverrides, silent, avoidPrevious)
    local rows = assignMechanic(zoneId, mechKey, {
        shuffle = true, keepLocks = keepOverrides == true, avoidPrevious = avoidPrevious,
    })
    if not rows then return nil end
    TP.lastMechanicShown = mechKey
    refreshUI()
    if not silent then TP.PrintCurrentAssignments(zoneId, mechKey) end
    return rows
end

function TP.SmartShuffleMechanic(zoneId, mechKey, keepOverrides)
    return TP.ShuffleRoleAssignedMechanic(zoneId, mechKey, keepOverrides ~= false, true, true) ~= nil
end

function TP.PrintCurrentAssignments(zoneId, mechKey)
    if not zoneId or not mechKey or not TP.savedAssignments then return end
    local group = TP.savedAssignments[zoneId]
    local rows = group and group[mechKey]
    if rows then TP.StartChatMessage(TP.FormatPositions(rows), CHAT_CHANNEL_PARTY, nil, zoneId, mechKey) end
end

local function validIndex(roles, index)
    return roles and type(index) == "number" and index >= 1 and index % 1 == 0 and roles[index] ~= nil
end

local function finishPlacement(zoneId, mechKey, rows, silent)
    saveAssignments(zoneId, mechKey, rows)
    refreshUI()
    if silent then TP.RefreshAssignmentDraft(zoneId, mechKey, rows)
    else TP.PrintCurrentAssignments(zoneId, mechKey) end
    return true
end

function TP.OverrideAssignment(zoneId, mechKey, positionIndex, playerName, makePersistent, silent, lockDisplaced)
    local roles = getSlotRoles(zoneId, mechKey)
    if not validIndex(roles, positionIndex) or type(playerName) ~= "string" then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end
    local name = TP.NormalizeName(playerName)
    local snapshot = TP.GetGroupSnapshot()
    if not name or not snapshot.byName[name] then
        TP.NotifyWarning("TP-GROUP-001")
        return false
    end
    local rows = getRows(zoneId, mechKey)
    if lockDisplaced then
        for i, row in ipairs(rows) do
            if row.name == name then
                return TP.MoveBuiltInAssignment(zoneId, mechKey, i, positionIndex, name)
            end
        end
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end
    local displacedName = rows[positionIndex].name
    local displaced = TP.ApplyManualAssignmentSwap(rows, positionIndex, name, makePersistent == true)
    if displaced == nil then return false end
    TP.RefreshPlacementRoles(rows, snapshot)
    if displaced then
        TP.NotifyWarning(nil, displacedName .. " is now unassigned because no empty position was available. Add a position or assign them manually.")
    end
    return finishPlacement(zoneId, mechKey, rows, silent)
end

function TP.MoveBuiltInAssignment(zoneId, mechKey, sourceIndex, targetIndex, playerName)
    local roles = getSlotRoles(zoneId, mechKey)
    if not validIndex(roles, sourceIndex) or not validIndex(roles, targetIndex) then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end
    local rows = getRows(zoneId, mechKey)
    if not TP.MoveAssignmentRows(rows, roles, sourceIndex, targetIndex, playerName, TP.GetGroupSnapshot()) then
        return false
    end
    return finishPlacement(zoneId, mechKey, rows, true)
end

function TP.SetAssignmentLocked(zoneId, mechKey, positionIndex, locked)
    local roles = getSlotRoles(zoneId, mechKey)
    if not validIndex(roles, positionIndex) or type(locked) ~= "boolean"
        or not hasAssignedPlayer(getStoredAssignmentRow(zoneId, mechKey, positionIndex)) then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end
    local rows = getRows(zoneId, mechKey)
    if not TP.SetAssignmentLockState(rows[positionIndex], locked) then return false end
    saveAssignments(zoneId, mechKey, rows)
    TP.lastMechanicShown = mechKey
    refreshUI()
    return true
end

function TP.ClearBuiltInAssignment(zoneId, mechKey, positionIndex)
    local roles = getSlotRoles(zoneId, mechKey)
    if not validIndex(roles, positionIndex) or not hasAssignedPlayer(getStoredAssignmentRow(zoneId, mechKey, positionIndex)) then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end
    local rows = getRows(zoneId, mechKey)
    if not TP.ClearAssignmentRow(rows[positionIndex]) then return false end
    TP.lastMechanicShown = mechKey
    return finishPlacement(zoneId, mechKey, rows, true)
end

function TP.AssignSpecificMechanic(zoneId, mechName, silent)
    TP.InvalidateGroupSnapshot()
    if TP.UI then
        TP.UI.customLastMechanicId = nil
        TP.UI.assignmentsManuallyCollapsed = false
    end
    TP.lastMechanicShown = mechName
    local rows = TP.AssignRoleAssignedMechanic(zoneId, mechName, silent)
    if not rows then TP.NotifyError("TP-ASSIGN-004") end
end
