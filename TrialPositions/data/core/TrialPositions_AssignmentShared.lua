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

function TP.ApplyManualAssignmentSwap(assignments, positionIndex, normalizedName)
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

        target.manual = true
        target.locked = true
    elseif oldIndex then
        local displacedName = target.name or "@Missing"
        assignments[oldIndex].name = displacedName
        assignments[oldIndex].manual = displacedName ~= "@Missing"
        assignments[oldIndex].locked = displacedName ~= "@Missing"
        target.name = normalizedName
        target.manual = true
        target.locked = true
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
            assignments[emptyIndex].manual = true
            assignments[emptyIndex].locked = true
        elseif target.name ~= "@Missing" then
            displacedPlayerWillBeUnassigned = true
        end

        target.name = normalizedName
        target.manual = true
        target.locked = true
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

