-- TrialPositions_UI_Navigation.lua
-- Trial selection and main panel visibility lifecycle.

local TP = TrialPositions
local UI = TP.UI

function UI:GetSelectedZoneId()
    if self.selectedZoneId and TP.IsSupportedTrialZone(self.selectedZoneId) then
        return self.selectedZoneId
    end
    local actualZoneId = TP.GetCurrentPlayerTrialZoneId()
    if actualZoneId then
        self.selectedZoneId = actualZoneId
        self.zoneSelectionSource = "zone"
        return actualZoneId
    end
    local defaultZoneId = TP.GetAlphabeticalFirstTrialZoneId()
    self.selectedZoneId = defaultZoneId
    self.zoneSelectionSource = "alphabetical"
    return defaultZoneId
end

function UI:ResolveSelectionForOpen()
    local actualZoneId = TP.GetCurrentPlayerTrialZoneId()
    if not actualZoneId then

        if self.selectedZoneId and TP.IsSupportedTrialZone(self.selectedZoneId) then
            return self.selectedZoneId
        end
        return self:GetSelectedZoneId()
    end

    if self.zoneSelectionSource == "manual" and self.selectedZoneId
        and TP.IsSupportedTrialZone(self.selectedZoneId) then
        return self.selectedZoneId
    end

    self.selectedZoneId = actualZoneId
    self.zoneSelectionSource = "zone"
    return actualZoneId
end

function UI:SetSelectedTrial(selection, isManual)
    local non_trial = selection == TP.NON_TRIALS_KEY
    local zone = tonumber(selection)
    if not non_trial and not TP.IsSupportedTrialZone(zone) then return end
    self:HideTrialDropdown()
    if not non_trial then self.selectedZoneId = zone end
    self.zoneSelectionSource = (non_trial or isManual) and "manual" or "zone"
    self.myAssignmentsTrialKey = non_trial and TP.NON_TRIALS_KEY or TP.GetCustomTrialKeyForZone(zone)
    if TP.SV then TP.SV.myAssignmentsTrialKey = self.myAssignmentsTrialKey end
    self.customLastMechanicId = nil
    TP.lastMechanicShown = nil
    self.assignmentsManuallyCollapsed = false
    if self.window and not self.window:IsHidden() then
        self:PopulateMechanicList()
    elseif TP.UpdateGroupEventSubscriptions then
        TP.UpdateGroupEventSubscriptions()
    end
    if non_trial then return true end
end

function UI:HandlePlayerActivated(deferRefresh)
    local previousZoneId = self.selectedZoneId
    local actualZoneId = TP.GetCurrentPlayerTrialZoneId()
    local zoneChanged = false
    if actualZoneId then

        local selectedGroupKey = TP.GetCustomTrialKeyForZone
            and TP.GetCustomTrialKeyForZone(actualZoneId) or nil
        zoneChanged = actualZoneId ~= previousZoneId or self.myAssignmentsTrialKey ~= selectedGroupKey
        if zoneChanged then
            self:HideTrialDropdown()
            TP.lastMechanicShown = nil
            self.assignmentsManuallyCollapsed = false
            self.customLastMechanicId = nil
            TP.lastCustomMechanicShown = nil
            self.myAssignmentsTrialKey = TP.GetCustomTrialKeyForZone
                and TP.GetCustomTrialKeyForZone(actualZoneId) or nil
            if TP.SV then TP.SV.myAssignmentsTrialKey = self.myAssignmentsTrialKey end
        end
        self.selectedZoneId = actualZoneId
        self.zoneSelectionSource = "zone"
    else

        if not self.selectedZoneId or not TP.IsSupportedTrialZone(self.selectedZoneId) then
            local defaultZoneId = TP.GetAlphabeticalFirstTrialZoneId()
            zoneChanged = defaultZoneId ~= previousZoneId
            if defaultZoneId then
                self.selectedZoneId = defaultZoneId
                self.zoneSelectionSource = "alphabetical"
            end
            if zoneChanged then
                TP.lastMechanicShown = nil
                self.assignmentsManuallyCollapsed = false
                self.customLastMechanicId = nil
                TP.lastCustomMechanicShown = nil

                if self.myAssignmentsTrialKey ~= TP.NON_TRIALS_KEY then
                    self.myAssignmentsTrialKey = TP.GetCustomTrialKeyForZone
                        and TP.GetCustomTrialKeyForZone(defaultZoneId) or nil
                    if TP.SV then TP.SV.myAssignmentsTrialKey = self.myAssignmentsTrialKey end
                end
            end
        end
    end

    if (not deferRefresh or zoneChanged) and self.panelEnabled
        and self.window and not self.window:IsHidden() then
        self:PopulateMechanicList()
    end
end

function UI:ShouldShow()
    if not self.panelEnabled then return false end
    return self:GetSelectedZoneId() ~= nil
end

function UI:RegisterFragment()
    if self.fragment or not self.window then return end
    local fragment = ZO_HUDFadeSceneFragment:New(self.window, nil, 0)
    fragment:SetConditional(function() return self:ShouldShow() end)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    self.fragment = fragment
end

function UI:EnsureShown()
    if self.panelEnabled and self.window and not self.window:IsHidden() then
        self:UpdatePanelMouseInteractionForUIMode()
        return true
    end
    local currentZoneId = self:ResolveSelectionForOpen()
    if not currentZoneId or not TP.IsSupportedTrialZone(currentZoneId) then
        return false
    end
    if not self.window then self:Create() end
    self.panelEnabled = true
    SCENE_MANAGER:SetInUIMode(true)
    self:RegisterFragment()
    self:PopulateMechanicList()

    self.window:SetHidden(false)
    if TP.UpdateGroupEventSubscriptions then TP.UpdateGroupEventSubscriptions() end
    if TP.ScheduleGroupRefresh then TP.ScheduleGroupRefresh() end
    return true
end

function UI:Toggle()
    if self.panelEnabled then
        local wasShown = self.window and not self.window:IsHidden()
        self:HideTrialDropdown()
        if self.CloseCustomAssignmentChildWindows then
            self:CloseCustomAssignmentChildWindows()
        end
        self.panelEnabled = false
        self:ClearButtons()
        if self.window then self.window:SetHidden(true) end

        if wasShown then SCENE_MANAGER:SetInUIMode(false) end
        if TP.UpdateGroupEventSubscriptions then TP.UpdateGroupEventSubscriptions() end
        return
    end

    local currentZoneId = self:ResolveSelectionForOpen()
    if not currentZoneId or not TP.IsSupportedTrialZone(currentZoneId) then
        TP.NotifyWarning(nil, "TrialPositions could not open a trial assignment because you are not currently in a supported trial. Enter a supported trial and try again.")
        return
    end

    if not self.window then self:Create() end
    self.panelEnabled = true
    SCENE_MANAGER:SetInUIMode(true)
    self:RegisterFragment()
    self:PopulateMechanicList()

    self.window:SetHidden(false)
    if TP.UpdateGroupEventSubscriptions then TP.UpdateGroupEventSubscriptions() end
    if TP.ScheduleGroupRefresh then TP.ScheduleGroupRefresh() end
end
