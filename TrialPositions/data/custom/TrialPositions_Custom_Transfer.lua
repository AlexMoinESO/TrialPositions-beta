-- TrialPositions_Custom_Transfer.lua

TrialPositions = TrialPositions or {}
local TP = TrialPositions
assert(type(TP.Custom) == "table", "TrialPositions_Custom_Model.lua must load before Custom_Transfer.lua")
local Custom = TP.Custom
assert(type(Custom._NormalizeRequiredRole) == "function", "Custom role normalization dependency is missing")
assert(type(Custom._EnsureTables) == "function", "Custom SavedVariables validator dependency is missing")
assert(type(Custom._CreateMechanicId) == "function", "Custom mechanic ID allocator dependency is missing")
assert(type(TP.TrimText) == "function", "TrialPositions_Utils.lua must load before Custom_Transfer.lua")
assert(type(TP.GetCustomTrialName) == "function", "Custom trial lookup dependency is missing")
assert(type(TP.GetCustomTrialZoneId) == "function", "Custom trial key lookup dependency is missing")
assert(type(TP.GetCustomMechanics) == "function", "Custom mechanic getter dependency is missing")
assert(type(TP.GetTrialData) == "function", "TrialPositions_Data.lua must load before Custom_Transfer.lua")
assert(type(TP.NON_TRIALS_KEY) == "string", "Custom Non-Trials key is missing")
assert(type(TP.NON_TRIALS_LABEL) == "string", "Custom Non-Trials label is missing")
assert(type(TP.NotifyInfo) == "function", "TrialPositions notification API is missing")
assert(type(TP.NotifySuccess) == "function", "TrialPositions notification API is missing")
assert(type(TP.NotifyWarning) == "function", "TrialPositions notification API is missing")
assert(type(TP.NotifyError) == "function", "TrialPositions notification API is missing")

local normalizeRequiredRole = Custom._NormalizeRequiredRole
local NON_TRIALS_KEY = TP.NON_TRIALS_KEY
local NON_TRIALS_LABEL = TP.NON_TRIALS_LABEL

local TRANSFER_ISSUES = {
    TPA_EMPTY_INPUT = {class = "WARNING", message = "Paste a complete TrialPositions assignment export code first."},
    TPA_WRONG_IMPORT_TYPE = {class = "WARNING", message = "This is an Appearance & Designs export, not an assignment export. Nothing was imported. Open Appearance & Designs and choose Import there."},
    TPA_INVALID_FORMAT = {class = "WARNING", id = "TP-TRANSFER-001"},
    TPA_INCOMPLETE = {class = "WARNING", id = "TP-TRANSFER-001"},
    TPA_CHECKSUM_FAILED = {class = "WARNING", id = "TP-TRANSFER-001"},
    TPA_INVALID_MECHANIC = {class = "WARNING", id = "TP-TRANSFER-001"},
    TPA_INVALID_POSITION = {class = "WARNING", id = "TP-TRANSFER-001"},
    TPA_INVALID_GROUP = {class = "WARNING", id = "TP-TRANSFER-001"},
    TPA_INVALID_TRIAL_NAME = {class = "WARNING", id = "TP-TRANSFER-001"},
    TPA_INVALID_ZONE_ID = {class = "WARNING", id = "TP-TRANSFER-001"},
    TPA_MISSING_ZONE_ID = {class = "WARNING", id = "TP-TRANSFER-001"},
    TPA_INVALID_NONTRIAL_GROUP = {class = "WARNING", id = "TP-TRANSFER-001"},
    TPA_DUPLICATE_GROUP = {class = "WARNING", id = "TP-TRANSFER-001"},
    TPA_EMPTY_BUNDLE = {class = "WARNING", id = "TP-TRANSFER-001"},
    TPA_UNSUPPORTED_VERSION = {class = "WARNING", id = "TP-TRANSFER-002"},
    TPA_UNSUPPORTED_GROUP = {class = "WARNING", id = "TP-TRANSFER-003"},
    TPA_ASSIGNMENT_LIMIT = {class = "WARNING", id = "TP-TRANSFER-007"},
    TPA_GROUP_LIMIT = {class = "WARNING", id = "TP-TRANSFER-007"},
    IMPORT_SIZE_LIMIT = {class = "WARNING", id = "TP-TRANSFER-007"},
    TPA_UNKNOWN_GROUP = {class = "WARNING", id = "TP-TRANSFER-006"},
    EXPORT_SIZE_LIMIT = {class = "WARNING", id = "TP-TRANSFER-008"},
    EXPORT_INVALID_DATA = {class = "ERROR", id = "TP-DATA-003"},
    EXPORT_INTERNAL = {class = "ERROR", id = "TP-TRANSFER-005"},
    SAVED_DATA_NOT_READY = {class = "ERROR", id = "TP-DATA-003"},
    EXPORT_GROUP_NOT_FOUND = {class = "WARNING", id = "TP-TRANSFER-006"},
    EXPORT_UNSUPPORTED_GROUP = {class = "WARNING", id = "TP-TRANSFER-003"},
    EXPORT_ASSIGNMENT_LIMIT = {class = "WARNING", id = "TP-TRANSFER-008"},
    ASSIGNMENT_CHANGED = {class = "WARNING", id = "TP-ASSIGN-001"},
    EXPORT_EMPTY = {class = "INFO", message = "This group has no custom assignments to export yet."},
    EXPORT_EMPTY_SELECTION = {class = "WARNING", message = "Select at least one custom assignment to export."},
}

function TP.NotifyTransferIssue(reasonCode)
    local issue = TRANSFER_ISSUES[reasonCode]
    assert(issue, "Unmapped TrialPositions transfer reason: " .. tostring(reasonCode))

    if issue.class == "INFO" then
        return TP.NotifyInfo(issue.message)
    elseif issue.class == "WARNING" then
        if issue.id then return TP.NotifyWarning(issue.id) end
        return TP.NotifyWarning(nil, issue.message)
    elseif issue.class == "ERROR" then
        return TP.NotifyError(issue.id)
    end
    assert(false, "Invalid TrialPositions transfer issue class: " .. tostring(issue.class))
end

local TPA_TRANSFER_MAX_CHARS = 28000
local TPA_IMPORT_EDIT_MAX_CHARS = TPA_TRANSFER_MAX_CHARS + 1

local TPA_ESTIMATED_ASSIGNMENTS_MIN = 90
local TPA_ESTIMATED_ASSIGNMENTS_MAX = 150


TP.TPA_TRANSFER_LIMITS = {
    maxChars = TPA_TRANSFER_MAX_CHARS,
    importEditMaxChars = TPA_IMPORT_EDIT_MAX_CHARS,
    estimatedAssignmentsMin = TPA_ESTIMATED_ASSIGNMENTS_MIN,
    estimatedAssignmentsMax = TPA_ESTIMATED_ASSIGNMENTS_MAX,
}

local function encode_byte(char)
    return string.format("%02X", string.byte(char))
end

local function decode_pair(pair)
    return string.char(tonumber(pair, 16))
end

function TP.TransferHexEncode(value)
    return (tostring(value or ""):gsub(".", encode_byte))
end

function TP.TransferHexDecode(value)
    if type(value) ~= "string" or (#value % 2) ~= 0 or value:find("[^%x]") then return nil end
    return (value:gsub("(%x%x)", decode_pair))
end

local hexEncode, hexDecode = TP.TransferHexEncode, TP.TransferHexDecode

function TP.TransferChecksum(value)
    local checksum = 0
    for index = 1, #value do
        checksum = (checksum * 31 + string.byte(value, index)) % 2147483647
    end
    return string.format("%08X", checksum)
end

local TPA_SEPARATOR = ";"

local TITLE_MAX_BYTES = 64
local POSITION_MAX_BYTES = 48
local MAX_ASSIGNMENTS = 500
local MAX_GROUPS = 30

-- Old and new formats use the same validated, byte-bounded plain text fields.
local function validatedText(value, maxBytes)
    if type(value) ~= "string" or #value > maxBytes or value:find("[|%c]")
        or not TP.UTF8CharacterCount(value) then return nil end
    local text = TP.TrimText(value, maxBytes)
    return text ~= "" and text or nil
end

local function appendMechanicExport(lines, mechanic, heading)
    if type(mechanic) ~= "table" then return false, "EXPORT_INVALID_DATA" end
    local title = validatedText(mechanic.title, TITLE_MAX_BYTES)
    local positions = mechanic.positions
    if not title or type(positions) ~= "table" or #positions < 1 or #positions > 12 then
        return false, "EXPORT_INVALID_DATA"
    end

    local record = "MECH" .. TPA_SEPARATOR .. hexEncode(title) .. TPA_SEPARATOR .. tostring(#positions)
    if heading then
        heading = TP.NormalizeAssignmentHeading(heading)
        if not heading then return false, "EXPORT_INVALID_DATA" end
        record = record .. TPA_SEPARATOR .. hexEncode(heading)
    end
    table.insert(lines, record)
    for index = 1, #positions do
        local position = positions[index]
        local positionName = type(position) == "table" and validatedText(position.name, POSITION_MAX_BYTES)
        if not positionName then return false, "EXPORT_INVALID_DATA" end
        table.insert(lines, "POS" .. TPA_SEPARATOR .. hexEncode(positionName) .. TPA_SEPARATOR .. normalizeRequiredRole(position.role))
    end
    return true
end

-- One writer for categorized exports, legacy exports and legacy conversion.
local function serializeBundle(trials, usesCategories, usesNonTrials)
    local lines = {"TPA", usesCategories and "BUNDLE;3" or (usesNonTrials and "BUNDLE;2" or "BUNDLE;1")}
    local included = 0
    for _, trial in ipairs(trials) do
        local name = validatedText(TP.TrimText(trial.name, TITLE_MAX_BYTES), TITLE_MAX_BYTES)
        if not name then return nil, "EXPORT_INVALID_DATA" end
        local zone = trial.kind == "nontrial" and "" or tostring(trial.zoneId)
        lines[#lines + 1] = "TRIAL;" .. trial.kind .. ";" .. zone .. ";" .. hexEncode(name)
        for _, mechanic in ipairs(trial.mechanics) do
            local heading = usesCategories and trial.headings[mechanic.id] or nil
            local appended, appendError = appendMechanicExport(lines, mechanic, heading)
            if not appended then return nil, appendError end
            included = included + 1
            if included > MAX_ASSIGNMENTS then return nil, "EXPORT_ASSIGNMENT_LIMIT" end
        end
    end
    if included == 0 then return nil, "EXPORT_EMPTY_SELECTION" end
    local payload = table.concat(lines, "\n")
    -- The suffix has a fixed length: newline, CHECK;, eight hexadecimal digits.
    if #payload + 15 > TPA_TRANSFER_MAX_CHARS then return nil, "EXPORT_SIZE_LIMIT" end
    return payload .. "\nCHECK;" .. TP.TransferChecksum(payload)
end

local function serializeSelectedMechanics(selectedItems)
    if type(selectedItems) ~= "table" or #selectedItems == 0 then
        return nil, "EXPORT_EMPTY_SELECTION"
    end

    local grouped, groupOrder = {}, {}
    local usesNonTrials, usesCategories, included = false, false, 0
    for _, item in ipairs(selectedItems) do
        if type(item) ~= "table" or type(item.trialKey) ~= "string" or type(item.mechanic) ~= "table"
            or type(item.mechanic.id) ~= "string" then
            return nil, "ASSIGNMENT_CHANGED"
        end
        local zoneId = TP.GetCustomTrialZoneId(item.trialKey)
        local kind = item.trialKey == NON_TRIALS_KEY and "nontrial" or (zoneId and "builtin")
        local trialName = TP.GetCustomTrialName(item.trialKey)
        if not kind or not trialName then return nil, "EXPORT_UNSUPPORTED_GROUP" end
        if kind == "nontrial" then usesNonTrials = true end
        local group = grouped[item.trialKey]
        if not group then
            group = {kind = kind, zoneId = zoneId, name = trialName, mechanics = {}, headings = {}, live = {}, seen = {}}
            for _, category in ipairs(TP.UI:OrganizerGroups(item.trialKey)) do
                for _, entry in ipairs(category) do
                    if entry.custom then
                        group.headings[entry.custom.id] = category.name
                        group.live[entry.custom.id] = entry.custom
                    end
                end
            end
            grouped[item.trialKey] = group
            groupOrder[#groupOrder + 1] = group
        end

        local id = item.mechanic.id
        local mechanic = group.live[id]
        if not mechanic then return nil, "ASSIGNMENT_CHANGED" end
        if not group.seen[id] then
            group.seen[id] = true
            included = included + 1
            if included > MAX_ASSIGNMENTS then return nil, "EXPORT_ASSIGNMENT_LIMIT" end
            if group.headings[id] ~= "General" then usesCategories = true end
            group.mechanics[#group.mechanics + 1] = mechanic
        end
    end

    local code, reason = serializeBundle(groupOrder, usesCategories, usesNonTrials)
    if not code and reason == "EXPORT_SIZE_LIMIT" and usesCategories then
        -- Do not silently drop categories. The caller may offer this explicitly
        -- labeled alternative, without changing the saved assignments.
        local legacy = serializeBundle(groupOrder, false, usesNonTrials)
        return nil, reason, legacy
    end
    return code, reason
end

local function serializeMechanics(trialKey, onlyMechanicId)
    if not TP.GetCustomTrialName(trialKey) then return nil, "EXPORT_GROUP_NOT_FOUND" end
    local items = {}
    for _, group in ipairs(TP.UI:OrganizerGroups(trialKey)) do
        for _, entry in ipairs(group) do
            if entry.custom and (not onlyMechanicId or entry.custom.id == onlyMechanicId) then
                table.insert(items, {trialKey = trialKey, mechanic = entry.custom})
            end
        end
    end
    if #items == 0 then return nil, onlyMechanicId and "ASSIGNMENT_CHANGED" or "EXPORT_EMPTY" end
    return serializeSelectedMechanics(items)
end

TP.ExportCustomMechanics = serializeMechanics
TP.ExportSelectedCustomMechanics = serializeSelectedMechanics

local function parseMechanicEntries(lines, index, stopAtTrial, hasCategories)
    local imported = {}
    while index <= #lines and not (stopAtTrial and (lines[index] or ""):match("^TRIAL;")) do
        local titleHex, countText, headingHex
        local heading = "General"
        if hasCategories then
            titleHex, countText, headingHex = (lines[index] or ""):match("^MECH;([^;]*);(%d+);([^;]*)$")
            heading = TP.NormalizeAssignmentHeading(hexDecode(headingHex))
            if not heading then return nil, index, "TPA_INVALID_MECHANIC" end
        else
            titleHex, countText = (lines[index] or ""):match("^MECH;([^;]*);(%d+)$")
        end
        if not titleHex then
            return nil, index, "TPA_INVALID_MECHANIC"
        end
        local title = validatedText(hexDecode(titleHex), TITLE_MAX_BYTES)
        local count = tonumber(countText)
        if not title or not count or count < 1 or count > 12 then
            return nil, index, "TPA_INVALID_MECHANIC"
        end
        index = index + 1

        local mechanic = {title = title, positions = {}, boss = heading}
        for _ = 1, count do
            local positionHex, role = (lines[index] or ""):match("^POS;([^;]*);(%w+)$")
            local positionName = validatedText(hexDecode(positionHex), POSITION_MAX_BYTES)
            local validRole = role == "tank" or role == "healer" or role == "dps" or role == "any"
            if not positionName or not validRole then
                return nil, index, "TPA_INVALID_POSITION"
            end
            table.insert(mechanic.positions, {
                name = positionName,
                role = role,
            })
            index = index + 1
        end
        table.insert(imported, mechanic)
        if #imported > MAX_ASSIGNMENTS then
            return nil, index, "TPA_ASSIGNMENT_LIMIT"
        end
    end
    if #imported == 0 then return nil, index, "TPA_EMPTY_BUNDLE" end
    return imported, index
end

local function validateTrialIdentity(sourceKind, sourceZoneText, trialNameHex)
    if sourceKind ~= "builtin" and sourceKind ~= "custom" and sourceKind ~= "nontrial" then
        return nil, "TPA_INVALID_GROUP"
    end
    local sourceTrialName = validatedText(hexDecode(trialNameHex), TITLE_MAX_BYTES)
    if not sourceTrialName then return nil, "TPA_INVALID_TRIAL_NAME" end

    local sourceZoneId
    if sourceZoneText and sourceZoneText ~= "" then
        sourceZoneId = tonumber(sourceZoneText)
        if not sourceZoneId or sourceZoneId < 1 or sourceZoneId ~= math.floor(sourceZoneId) then
            return nil, "TPA_INVALID_ZONE_ID"
        end
    end
    if sourceKind == "builtin" and not sourceZoneId then
        return nil, "TPA_MISSING_ZONE_ID"
    end
    if sourceKind == "nontrial" then
        if sourceZoneId or sourceTrialName ~= NON_TRIALS_LABEL then
            return nil, "TPA_INVALID_NONTRIAL_GROUP"
        end
    end
    return {kind = sourceKind, name = sourceTrialName, zoneId = sourceZoneId}
end

local function detectTransferMarker(text)
    local prefix = text:sub(1, 128)
    prefix = prefix:gsub("^\239\187\191", "")
    prefix = prefix:gsub("^%s*```[%w_-]*%s*", "")

    if prefix:match("^%s*TPD[%sB]") then return "TPD" end
    if prefix:match("^%s*TPA[%sB]") then return "TPA" end
    if prefix:match("^%s*TPCA4[%sB]") then return "TPCA4" end
    return nil
end

local function parseCustomExport(text)
    if type(text) ~= "string" then
        return nil, "TPA_EMPTY_INPUT"
    end


    if detectTransferMarker(text) == "TPD" then
        return nil, "TPA_WRONG_IMPORT_TYPE"
    end

    if #text > TPA_TRANSFER_MAX_CHARS then
        return nil, "IMPORT_SIZE_LIMIT"
    end
    if TP.TrimText(text, TPA_TRANSFER_MAX_CHARS + 1) == "" then
        return nil, "TPA_EMPTY_INPUT"
    end

    text = TP.NormalizeTransferEnvelope(text)

    text = text:gsub("^(%s*TPA)(BUNDLE;[123])", "%1\n%2")
    text = text:gsub("^(%s*TPCA4)(BUNDLE;[123])", "%1\n%2")
    text = text:gsub("TRIAL;", "\nTRIAL;")
    text = text:gsub("MECH;", "\nMECH;")
    text = text:gsub("POS;", "\nPOS;")
    text = text:gsub("CHECK;", "\nCHECK;")

    local lines = {}
    for record in text:gmatch("%S+") do
        lines[#lines + 1] = record
    end
    local formatMarker = lines[1]
    if formatMarker == "TPD" then
        return nil, "TPA_WRONG_IMPORT_TYPE"
    end
    if formatMarker ~= "TPA" and formatMarker ~= "TPCA4" then
        return nil, "TPA_INVALID_FORMAT"
    end

    local checkPattern = "^CHECK;([%x]+)$"
    local suppliedChecksum = (lines[#lines] or ""):match(checkPattern)
    if not suppliedChecksum or #suppliedChecksum ~= 8 then
        return nil, "TPA_INCOMPLETE"
    end
    table.remove(lines)
    local payload = table.concat(lines, "\n")
    if string.upper(suppliedChecksum) ~= TP.TransferChecksum(payload) then
        return nil, "TPA_CHECKSUM_FAILED"
    end

    local bundleVersion = lines[2]
    if bundleVersion ~= "BUNDLE;1" and bundleVersion ~= "BUNDLE;2" and bundleVersion ~= "BUNDLE;3" then
        return nil, "TPA_UNSUPPORTED_VERSION"
    end
    local trials, seenGroups = {}, {}
    local index, totalMechanics = 3, 0
    while index <= #lines do
        local parsedKind, sourceZoneText, trialNameHex = (lines[index] or ""):match("^TRIAL;([%a]+);([^;]*);([^;]*)$")
        if not parsedKind then return nil, "TPA_INVALID_GROUP" end
        local identity, identityError = validateTrialIdentity(parsedKind, sourceZoneText, trialNameHex)
        if not identity then return nil, identityError end
        if identity.kind == "custom" then
            return nil, "TPA_UNSUPPORTED_GROUP"
        end
        if identity.kind == "nontrial" and bundleVersion == "BUNDLE;1" then
            return nil, "TPA_UNSUPPORTED_VERSION"
        end
        local groupKey = identity.kind == "nontrial"
            and NON_TRIALS_KEY or ("zone:" .. tostring(identity.zoneId))
        if seenGroups[groupKey] then
            return nil, "TPA_DUPLICATE_GROUP"
        end
        seenGroups[groupKey] = true
        index = index + 1
        local mechanics, nextIndex, mechanicError = parseMechanicEntries(lines, index, true, bundleVersion == "BUNDLE;3")
        if not mechanics then return nil, mechanicError end
        identity.mechanics = mechanics
        index = nextIndex
        totalMechanics = totalMechanics + #mechanics
        if totalMechanics > MAX_ASSIGNMENTS then return nil, "TPA_ASSIGNMENT_LIMIT" end
        table.insert(trials, identity)
        if #trials > MAX_GROUPS then return nil, "TPA_GROUP_LIMIT" end
    end
    if #trials == 0 then return nil, "TPA_EMPTY_BUNDLE" end

    return {format = "TPA", trials = trials}
end

-- Convert a validated categorized code to the previous transfer format without
-- changing the assignments or their local categories.
function TP.ExportLegacyAssignmentCode(text)
    local source, reason = parseCustomExport(text)
    if not source then return nil, reason end
    local usesNonTrials = false
    for _, trial in ipairs(source.trials) do
        if trial.kind == "nontrial" then usesNonTrials = true end
    end
    return serializeBundle(source.trials, false, usesNonTrials)
end

local function findMatchingImportTrial(source)
    if source.kind == "custom" then
        return nil, nil, "unsupported_custom_trial"
    end
    if source.kind == "nontrial" then
        return NON_TRIALS_KEY, TP.GetCustomTrialName(NON_TRIALS_KEY)
    end
    if source.zoneId and TP.GetTrialData(source.zoneId) then
        local key = "zone:" .. tostring(source.zoneId)
        return key, TP.GetCustomTrialName(key)
    end
    return nil, nil, "missing"
end

local function importMechanics(text)
    if not Custom._EnsureTables() then
        return false, "SAVED_DATA_NOT_READY"
    end
    local source, parseError = parseCustomExport(text)
    if not source then return false, parseError end

    local plan, firstTrialKey, firstTrialName, totalImported = {}, nil, nil, 0
    for _, sourceTrial in ipairs(source.trials or {}) do
        local destinationTrialKey, destinationTrialName, matchStatus = findMatchingImportTrial(sourceTrial)
        if not destinationTrialKey then
            if matchStatus == "unsupported_custom_trial" then
                return false, "TPA_UNSUPPORTED_GROUP"
            end
            return false, "TPA_UNKNOWN_GROUP"
        end

        if not firstTrialKey then
            firstTrialKey, firstTrialName = destinationTrialKey, destinationTrialName
        end

        local storedMechanics = TP.SV.customMechanics[destinationTrialKey]
        local existing = type(storedMechanics) == "table" and storedMechanics or {}
        local usedTitles = {}
        for _, current in ipairs(existing) do
            usedTitles[string.lower(current.title or "")] = true
        end
        local prepared = {}
        for _, incoming in ipairs(sourceTrial.mechanics or {}) do
            local imported = incoming
            local baseTitle = imported.title
            local uniqueTitle, suffix = baseTitle, 2
            while usedTitles[string.lower(uniqueTitle)] do
                local suffixText = " (Imported " .. tostring(suffix) .. ")"
                uniqueTitle = TP.TrimText(baseTitle, TITLE_MAX_BYTES - #suffixText) .. suffixText
                suffix = suffix + 1
            end
            usedTitles[string.lower(uniqueTitle)] = true
            imported.title = uniqueTitle
            imported.id = nil
            table.insert(prepared, imported)
        end
        table.insert(plan, {trialKey = destinationTrialKey, mechanics = prepared})
        totalImported = totalImported + #prepared
    end


    -- Share one ID index across the entire import batch.
    local used_ids = Custom._IndexMechanicIds()
    local firstId
    for _, trialPlan in ipairs(plan) do
        local target = TP.GetCustomMechanics(trialPlan.trialKey)
        local resolveHeading = TP.CreateAssignmentHeadingResolver(trialPlan.trialKey, true)
        local resolved = {}
        for _, mechanic in ipairs(trialPlan.mechanics) do
            local heading = mechanic.boss or "General"
            if not resolved[heading] then
                resolved[heading] = resolveHeading(heading)
            end
            mechanic.boss = resolved[heading]
            mechanic.id = Custom._CreateMechanicId(used_ids)
            firstId = firstId or mechanic.id
            table.insert(target, mechanic)
        end
    end
    return true, totalImported, firstTrialKey, firstTrialName, #plan, firstId
end

TP.ImportCustomMechanics = importMechanics
