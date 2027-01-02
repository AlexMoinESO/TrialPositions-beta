-- TrialPositions_AssignmentShared.lua
-- Shared assignment row operations, shuffle matching and cross-model reset.

local TP = TrialPositions

function TP.NormalizeAssignmentRow(row)
    if type(row.name) ~= "string" or row.name == "" or row.name == "@Missing" then
        row.name, row.assignedRole = "@Missing", nil
        row.manual, row.locked = false, false
    else
        local legacy = row.override == true
        row.manual = row.manual == true or (row.manual == nil and legacy)
        row.locked = row.manual or row.locked == true or (row.locked == nil and legacy)
    end
    row.override = nil
    return row
end

-- Use augmenting paths to match eligible players to unique slots.
function TP.BuildShuffleAssignmentMap(slotIndexes, candidates, previousNames, canAssign)
    if type(slotIndexes) ~= "table" or type(candidates) ~= "table"
        or type(previousNames) ~= "table" or type(canAssign) ~= "function" then
        return {}, 0
    end

    local candidatePool, candidateSeen = {}, {}
    for _, candidate in ipairs(candidates) do
        if type(candidate) == "table" and type(candidate.name) == "string"
            and candidate.name ~= "" and candidate.name ~= "@Missing"
            and not candidateSeen[candidate.name] then
            candidateSeen[candidate.name] = true
            candidatePool[#candidatePool + 1] = candidate
        end
    end
    if #candidatePool == 0 or #slotIndexes == 0 then return {}, 0 end

    local orderedSlots, preferredEdges, allEdges = {}, {}, {}
    for _, slotIndex in ipairs(slotIndexes) do
        orderedSlots[#orderedSlots + 1] = slotIndex
        local alternatives, previous = {}, {}
        local previousName = previousNames[slotIndex]
        for candidateIndex, candidate in ipairs(candidatePool) do
            if canAssign(slotIndex, candidate) then
                if candidate.name == previousName then
                    previous[#previous + 1] = candidateIndex
                else
                    alternatives[#alternatives + 1] = candidateIndex
                end
            end
        end
        TP.ShuffleTable(alternatives)
        TP.ShuffleTable(previous)
        preferredEdges[slotIndex] = alternatives
        allEdges[slotIndex] = {}
        for _, candidateIndex in ipairs(alternatives) do
            allEdges[slotIndex][#allEdges[slotIndex] + 1] = candidateIndex
        end
        for _, candidateIndex in ipairs(previous) do
            allEdges[slotIndex][#allEdges[slotIndex] + 1] = candidateIndex
        end
    end
    TP.ShuffleTable(orderedSlots)

    local candidateToSlot, slotToCandidate = {}, {}
    local function tryMatch(slotIndex, visitedCandidates, allowPrevious)
        local edges = allowPrevious and allEdges[slotIndex] or preferredEdges[slotIndex]
        for _, candidateIndex in ipairs(edges or {}) do
            if not visitedCandidates[candidateIndex] then
                visitedCandidates[candidateIndex] = true
                local previousSlot = candidateToSlot[candidateIndex]
                if not previousSlot or tryMatch(previousSlot, visitedCandidates, false) then
                    candidateToSlot[candidateIndex] = slotIndex
                    slotToCandidate[slotIndex] = candidateIndex
                    return true
                end
            end
        end
        return false
    end

    -- Prefer new assignments first; allow previous players for remaining slots.
    for _, slotIndex in ipairs(orderedSlots) do
        tryMatch(slotIndex, {}, false)
    end
    for _, slotIndex in ipairs(orderedSlots) do
        if not slotToCandidate[slotIndex] then
            tryMatch(slotIndex, {}, true)
        end
    end

    local result, assignedCount = {}, 0
    for slotIndex, candidateIndex in pairs(slotToCandidate) do
        result[slotIndex] = candidatePool[candidateIndex]
        assignedCount = assignedCount + 1
    end
    return result, assignedCount
end

-- Role IDs are an interface to the roster; Any is an add-on-only role.
function TP.AssignmentRoleId(role)
    if role == "tank" then return LFG_ROLE_TANK end
    if role == "healer" then return LFG_ROLE_HEAL end
    if role == "dps" then return LFG_ROLE_DPS end
    if role == TP.ASSIGNMENT_ROLE_ANY then return TP.ASSIGNMENT_ROLE_ANY end
end

function TP.AssignmentRoleMatches(requiredRole, actualRole)
    return requiredRole == TP.ASSIGNMENT_ROLE_ANY or requiredRole == actualRole
end

local function setPlacement(row, member, locked)
    row.name = member and member.name or "@Missing"
    row.assignedRole = member and member.role or nil
    row.manual = member ~= nil and locked == true
    row.locked = row.manual
    row.override = nil
end

-- Mutates only the supplied rows. Persistence, notices and UI belong to callers.
-- The roster snapshot is read-only. Nil means the player is browsing without a group.
function TP.AssignRosterSlots(rows, roles, snapshot, options)
    local shuffle = options.shuffle == true
    local keepLocks = options.keepLocks ~= false
    local avoidPrevious = shuffle and options.avoidPrevious == true
    if not snapshot then
        for _, row in ipairs(rows) do
            if shuffle then setPlacement(row, nil)
            elseif not keepLocks then row.manual, row.locked = false, false end
        end
        return rows, false
    end

    local fixed, flexible, used, previous = {}, {}, {}, {}
    local duplicates = false
    for i, row in ipairs(rows) do
        previous[i] = row.name
        if roles[i] == TP.ASSIGNMENT_ROLE_ANY then
            flexible[#flexible + 1] = i
        else
            fixed[#fixed + 1] = i
        end
    end
    local function retain(i)
        local row = rows[i]
        local member = snapshot.byName[row.name]
        local pinned = keepLocks and row.locked == true
        local manual = not shuffle and row.manual == true
        if member and used[member.name] then duplicates = true end
        if member and not used[member.name] and (pinned or manual
            or (not shuffle and (not member.roleId or TP.AssignmentRoleMatches(roles[i], member.roleId)))) then
            used[member.name] = true
            row.assignedRole = member.role or row.assignedRole
            if not keepLocks then row.manual, row.locked = false, false end
        else
            setPlacement(row, nil)
        end
    end
    -- Explicit locks win over automatic placements. Automatic Any placements
    -- are released until all fixed role slots have had their opportunity.
    for i, row in ipairs(rows) do
        if keepLocks and row.locked then retain(i) end
    end
    for _, i in ipairs(fixed) do
        if not (keepLocks and rows[i].locked) then retain(i) end
    end
    for _, i in ipairs(flexible) do
        local row = rows[i]
        if not (keepLocks and row.locked) then
            if not shuffle and row.manual then retain(i)
            else setPlacement(row, nil) end
        end
    end

    local players = shuffle and snapshot.players or snapshot.onlineFirstPlayers
    local function fill(slots, preservePrevious)
        local open, candidates = {}, {}
        for _, i in ipairs(slots) do
            if rows[i].name == "@Missing" then open[#open + 1] = i end
        end
        if #open == 0 then return end
        for _, member in ipairs(players) do
            if member.roleId and not used[member.name] then candidates[#candidates + 1] = member end
        end
        local function place(i, member)
            setPlacement(rows[i], member)
            if member then used[member.name] = true end
        end
        local function matches(i, member)
            return TP.AssignmentRoleMatches(roles[i], member.roleId)
        end
        if avoidPrevious then
            local matched = TP.BuildShuffleAssignmentMap(open, candidates, previous, matches)
            for _, i in ipairs(open) do place(i, matched[i]) end
            return
        end
        if shuffle then
            TP.ShuffleTable(candidates)
        elseif preservePrevious then
            for _, i in ipairs(open) do
                local member = snapshot.byName[previous[i]]
                if member and member.roleId and not used[member.name] then place(i, member) end
            end
        end
        for _, i in ipairs(open) do
            if rows[i].name == "@Missing" then
                for _, member in ipairs(candidates) do
                    if not used[member.name] and matches(i, member) then
                        place(i, member)
                        break
                    end
                end
            end
        end
    end
    fill(fixed, false)
    fill(flexible, true)
    return rows, duplicates
end

-- A deliberate drag can move locked players, but only when both roles fit.
function TP.MoveAssignmentRows(rows, roles, sourceIndex, targetIndex, name, snapshot)
    local source, target = rows[sourceIndex], rows[targetIndex]
    if not source or not target or sourceIndex == targetIndex or name == "@Missing" or source.name ~= name then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end
    local member = snapshot.byName[name]
    local displaced = target.name ~= "@Missing" and snapshot.byName[target.name] or nil
    if not member or (target.name ~= "@Missing" and not displaced) then
        TP.NotifyWarning("TP-GROUP-002")
        return false
    end
    if not TP.AssignmentRoleMatches(roles[targetIndex], member.roleId)
        or (displaced and not TP.AssignmentRoleMatches(roles[sourceIndex], displaced.roleId)) then
        TP.NotifyDragRoleProtection()
        return false
    end
    setPlacement(source, displaced, true)
    setPlacement(target, member, true)
    return true
end

-- Reuse the lock-checked manual swap for both template types, including role metadata.
function TP.RefreshPlacementRoles(rows, snapshot)
    for _, row in ipairs(rows) do
        local member = snapshot.byName[row.name]
        row.assignedRole = member and member.role or nil
    end
end

function TP.ApplyManualAssignmentSwap(assignments, positionIndex, normalizedName, persist)
    persist = persist ~= false
    local target = assignments[positionIndex]
    if type(target) ~= "table" then
        TP.NotifyWarning("TP-ASSIGN-001")
        return nil
    end

    local matchingIndices = {}
    local oldIndex
    for index, assignment in ipairs(assignments) do
        if assignment.name == normalizedName then
            matchingIndices[#matchingIndices + 1] = index
            if index == positionIndex then oldIndex = index end
        end
    end
    if not oldIndex then oldIndex = matchingIndices[1] end

    -- Validate affected locks before changing any assignments.
    if target.locked == true then
        TP.NotifyWarning("TP-ASSIGN-002")
        return nil
    end
    for _, index in ipairs(matchingIndices) do
        if index ~= positionIndex and assignments[index].locked == true then
            TP.NotifyWarning("TP-ASSIGN-002")
            return nil
        end
    end

    -- Remove duplicate occurrences only after lock validation succeeds.
    for _, index in ipairs(matchingIndices) do
        if index ~= oldIndex then
            local duplicate = assignments[index]
            duplicate.name = "@Missing"
            duplicate.assignedRole = nil
            duplicate.manual = false
            duplicate.locked = false
            duplicate.override = nil
        end
    end

    local displacedPlayerWillBeUnassigned = false
    if oldIndex == positionIndex then

        target.manual = persist
        target.locked = persist
    elseif oldIndex then
        local displacedName = target.name or "@Missing"
        assignments[oldIndex].name = displacedName
        assignments[oldIndex].manual = persist and displacedName ~= "@Missing"
        assignments[oldIndex].locked = persist and displacedName ~= "@Missing"
        target.name = normalizedName
        target.manual = persist
        target.locked = persist
    else
        local emptyIndex
        for index, assignment in ipairs(assignments) do
            if index ~= positionIndex and assignment.name == "@Missing" then
                emptyIndex = index
                break
            end
        end

        if emptyIndex and target.name ~= "@Missing" then
            assignments[emptyIndex].name = target.name
            assignments[emptyIndex].manual = persist
            assignments[emptyIndex].locked = persist
        elseif target.name ~= "@Missing" then
            displacedPlayerWillBeUnassigned = true
        end

        target.name = normalizedName
        target.manual = persist
        target.locked = persist
    end

    -- Recover duplicate saved occupants without preferring an automatic row over a lock.
    local seen = {[normalizedName] = true}
    for _, locked in ipairs({true, false}) do
        for i, row in ipairs(assignments) do
            if i ~= positionIndex and row.name ~= "@Missing" and (row.locked == true) == locked then
                if seen[row.name] then setPlacement(row, nil)
                else seen[row.name] = true end
            end
        end
    end
    return displacedPlayerWillBeUnassigned
end

function TP.SetAssignmentLockState(assignment, locked)
    if type(assignment) ~= "table" or type(assignment.name) ~= "string"
        or assignment.name == "" or assignment.name == "@Missing"
        or type(locked) ~= "boolean" then
        return false
    end
    local shouldLock = locked
    assignment.locked = shouldLock
    assignment.manual = shouldLock
    assignment.override = nil
    return true
end

function TP.ClearAssignmentRow(assignment)
    if type(assignment) ~= "table" or type(assignment.name) ~= "string"
        or assignment.name == "" or assignment.name == "@Missing" then
        return false
    end
    if assignment.locked == true then
        TP.NotifyWarning("TP-ASSIGN-002")
        return false
    end

    assignment.name = "@Missing"
    assignment.assignedRole = nil
    assignment.manual = false
    assignment.locked = false
    assignment.override = nil
    return true
end

function TP.ClearAllPlayerAssignments()
    TP.InvalidateGroupSnapshot()
    TP.savedAssignments = {}

    if TP.SV then
        TP.SV.savedAssignments = TP.savedAssignments
        TP.SV.customAssignments = {}

        local assignmentTrash = TP.SV.customAssignmentTrash
        if type(assignmentTrash) == "table" then
            for _, entry in ipairs(assignmentTrash) do
                if type(entry) == "table" then
                    entry.assignments = {}
                end
            end
        end
    end

    TP.lastMechanicShown = nil
    TP.lastCustomMechanicShown = nil
    return true
end

