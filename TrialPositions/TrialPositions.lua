-- TrialPositions.lua
TrialPositions = TrialPositions or {}
local TP = TrialPositions

local RELEASE_VERSION = "2.6.0 Beta 2"
local DISPLAY_VERSION = RELEASE_VERSION:gsub("^(%d+%.%d+)%.0(.*)$", "%1%2")
local BUILD_CHANNEL = "Stable"
if RELEASE_VERSION:match(" Beta$") or RELEASE_VERSION:match(" Beta %d+$") then
    BUILD_CHANNEL = "Public Beta"
    DISPLAY_VERSION = RELEASE_VERSION
elseif RELEASE_VERSION:match(" RC$") or RELEASE_VERSION:match(" RC %d+$") then
    BUILD_CHANNEL = "Release Candidate"
end

TP.VERSION = {
    canonical = RELEASE_VERSION,
    display = DISPLAY_VERSION,
    channel = BUILD_CHANNEL,
}
TP.version = TP.VERSION.display

function TP.Toggle()
    TP.UI:Toggle()
end

local function registerKeybinds()
    ZO_CreateStringId("SI_BINDING_NAME_TRIALPOSITIONS_PANEL_KEYBIND", "Toggle TrialPositions")
end

local function registerSlashCommands()
    SLASH_COMMANDS["/tp"] = TP.Toggle
    SLASH_COMMANDS["/tpsettings"] = TP.OpenSettings
end

local REQUIRED_ADDON_FUNCTIONS = {
    "SetPreferredPlayerRole",
    "NormalizeAssignmentRow",
    "ResetTrialNameCache",
    "GetTrialDisplayName",
    "SafeIdCounter",
    "TransferChecksum",
    "TransferHexEncode",
    "TransferHexDecode",
    "InvalidateGroupSnapshot",
    "GetGroupMemberByName",
    "GetAssignmentPlayerStatus",
    "ClearGroupMemberRoleOverride",
    "ClearUnresolvedGroupRoleOverrides",
    "ClearGroupRoleOverrides",
    "SetGroupMemberRoleOverride",
    "ResolveGroupMemberRoleOverride",
    "GetCustomTrialZoneId",
    "GetCustomTrialKeyForZone",
    "ClearAllPlayerAssignments",
    "GetTrialData",
    "GetMechanicAssignmentStrategy",
    "GetMechanicAssignment",
    "AssignKnotAssignments",
    "AssignHoFAssignments",
    "AssignRoleAssignedMechanic",
    "GetMechanicPositions",
    "MigrateBuiltInAssignments",
    "AssignToPositions",
    "InitializeCustomAssignments",
    "InitializeSettings",
    "OpenSettings",
}

local REQUIRED_UI_METHODS = {
    "Create",
    "Toggle",
    "RegisterFragment",
    "HandlePlayerActivated",
    "RefreshDeathIndicator",
    "RefreshAssignmentRows",
    "UpdateAssignmentLabel",
    "PopulateMechanicList",
    "BuildTrialRows",
    "BuildManagementRows",
    "AppendCustomRows",
    "GetSelectedCustomMechanicId",
    "GetSelectedZoneId",
}

local function validateRequiredDependencies()
    assert(type(TP.UI) == "table", "TrialPositions: required UI module did not load; check the manifest load order.")
    for _, name in ipairs(REQUIRED_ADDON_FUNCTIONS) do
        assert(type(TP[name]) == "function",
            "TrialPositions: required function TP." .. name .. " is unavailable; check the manifest load order.")
    end
    for _, name in ipairs(REQUIRED_UI_METHODS) do
        assert(type(TP.UI[name]) == "function",
            "TrialPositions: required UI method TP.UI." .. name .. " is unavailable; check the manifest load order.")
    end
    assert(type(TP.GroupRuntime) == "table" and type(TP.GroupRuntime.ValidateEvents) == "function"
        and type(TP.GroupRuntime.OnPlayerActivated) == "function" and type(TP.GroupRuntime.IsActive) == "function",
        "TrialPositions: group runtime module did not load; check the manifest load order.")
    TP.GroupRuntime.ValidateEvents()
end

local function onAddonLoaded(event, addonName)
    if addonName ~= "TrialPositions" then return end

    validateRequiredDependencies()

    TP.SV = ZO_SavedVars:NewAccountWide("TrialPositions_SavedVars", 1, nil, {
        version = 1,
        savedAssignments = {},
        theme = "dark",
        windowOpacity = 95,
        showAssignmentChatButton = true,
        customThemes = {},
        selectedCustomTheme = nil,
        nextCustomThemeId = 1,
        pendingCustomThemeName = "",
        customTrials = {},
        customMechanics = {},
        customAssignments = {},
        assignmentLists = {},
        customAssignmentTrash = {},
        nextCustomMechanicId = 1,
        assignmentLayoutVersion = 1,
    }, GetWorldName())

    local legacyPanelPosition = TP.SV.panelPosition
    if type(legacyPanelPosition) == "table"
        and tonumber(legacyPanelPosition.x) == 500
        and tonumber(legacyPanelPosition.y) == 300 then
        TP.SV.panelPosition = nil
    end

    TP.SV.freeAssignments = nil
    if type(TP.SV.customThemes) ~= "table" then TP.SV.customThemes = {} end
    if type(TP.SV.customThemeTrash) ~= "table" then TP.SV.customThemeTrash = {} end
    TP.SV.nextCustomThemeId = TP.SafeIdCounter(TP.SV.nextCustomThemeId)
    if type(TP.SV.pendingCustomThemeName) ~= "string" then TP.SV.pendingCustomThemeName = "" end

    if TP.SV.theme == "pink" then TP.SV.theme = "pinkDark" end
    if TP.SV.theme ~= "custom" and not TP.Themes:IsBuiltIn(TP.SV.theme) then
        TP.SV.theme = "dark"
    end
    if TP.SV.theme == "custom" then
        local selectedExists = false
        for _, preset in ipairs(TP.SV.customThemes) do
            if type(preset) == "table" and preset.id == TP.SV.selectedCustomTheme and type(preset.colors) == "table" then
                selectedExists = true
                break
            end
        end
        if not selectedExists then TP.SV.theme = "dark" end
    end

    TP.SV.mainUIScale = nil
    TP.SV.menuScale = nil
    TP.SV.scaleDefaultsVersion = nil
    TP.SV.menuScaleVersion = nil

    if type(TP.SV.savedAssignments) ~= "table" then TP.SV.savedAssignments = {} end
    TP.savedAssignments = TP.SV.savedAssignments

    TP.MigrateBuiltInAssignments(TP.SV)

    TP.SV.savedAssignments = TP.savedAssignments
    TP.freeAssignments = nil

    TP.UI:Create()
    TP.InitializeCustomAssignments()
    assert(type(TP.RefreshActiveCustomAssignments) == "function",
        "TrialPositions: required custom-assignment initializer did not expose TP.RefreshActiveCustomAssignments.")
    TP.InitializeSettings()
    registerKeybinds()
    registerSlashCommands()

    TP.SetPreferredPlayerRole(GetSelectedLFGRole())

    EVENT_MANAGER:RegisterForEvent("TrialPositions_PlayerActivated", EVENT_PLAYER_ACTIVATED,
        TP.GroupRuntime.OnPlayerActivated)

    TP.UpdateGroupEventSubscriptions()

    EVENT_MANAGER:UnregisterForEvent("TrialPositions", EVENT_ADD_ON_LOADED)
end

EVENT_MANAGER:RegisterForEvent("TrialPositions", EVENT_ADD_ON_LOADED, onAddonLoaded)
