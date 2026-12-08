local Booty = BootyGuild
local RosterManagement = Booty.Modules.RosterManagement
local IsRosterVisible = RosterManagement.IsVisible

function RosterManagement.CreateGuildActionHandler(options)
    local pendingAction
    local function Finish(apiFunction, verb)
        if pendingAction and type(apiFunction) == "function" then
            local memberName = pendingAction.name
            if not Booty.Services.Roster.PerformMemberAction(pendingAction.action, memberName) then pendingAction = nil; return end
            options.printMessage(verb .. " requested for " .. memberName .. ".")
            options.queueRefresh()
        end
        pendingAction = nil
    end
    StaticPopupDialogs["BOOTY_GUILD_REMOVE"] = {
        bootyProjectTitle = "Remove Guild Member", bootyProjectOwner = options.owner,
        text = "%s", button1 = "Remove", button2 = "Cancel",
        OnAccept = function() Finish(GuildUninvite, "Removal") end,
        OnCancel = function() pendingAction = nil end,
        timeout = 0, whileDead = 1, hideOnEscape = 1,
    }
    return function(action, requestedMember)
        if action == "refresh" then options.queueRefresh(); return end
        local data = options.getData()
        local member = requestedMember or options.findMember(data, options.getSelectedName())
        if not member or not Booty.Services.Roster.CanManage(action, member) then return end
        if action == "group" then
            Booty.Services.Roster.PerformMemberAction("group", member.name); return
        elseif action == "remove" then
            pendingAction = { name = member.name, action = action }
            Booty.UI.ComponentsAPI.ShowOpaquePopup("BOOTY_GUILD_REMOVE", "Remove " .. member.name .. " from the guild?")
            return
        end
        if action == "promote" or action == "demote" then
            if Booty.Services.Roster.PerformMemberAction(action,member.name) then
                options.printMessage((action=="promote" and "Promotion" or "Demotion").." requested for "..member.name..".")
                options.queueRefresh()
            end
        end
    end
end

function RosterManagement.BindPermissionEvents(page)
    local watcher = Booty.UI.ComponentsAPI.CreateContainer(nil, page)
    local function Refresh(force)
        if not IsRosterVisible(page) then return end
        local C, service = Booty.UI.ComponentsAPI, Booty.Services.Roster
        if service.ReadManagementState then
            local flags, rank, rankCount, playerName = service.ReadManagementState()
            if not force and watcher.managementFlags == flags and watcher.managementRank == rank
                and watcher.managementRankCount == rankCount and watcher.managementPlayer == playerName then return end
            watcher.managementFlags, watcher.managementRank = flags, rank
            watcher.managementRankCount, watcher.managementPlayer = rankCount, playerName
        end
        if service.CanManage("invite") then C.SetButtonEnabled(page.guildAddButton, true); page.guildAddButton:Show() else page.guildAddButton:Hide() end
        if service.CanManage("control") then page.guildControlButton:Show() else page.guildControlButton:Hide() end
        if page.layoutControls then RosterManagement.LayoutChrome(page, page.layoutControls, page.footer.motd:GetText()) end
        if page.noteTarget and not service.CanManage(page.noteTarget.key) and page.noteEditor then page.noteEditor:Hide(); page.noteTarget = nil end
        if page.detailsWindow and page.detailsWindow:IsVisible() and page.detailsWindow.displayedMember then
            RosterManagement.BindMemberDetails(page.detailsWindow, page.detailsWindow.displayedMember)
        end
        if page.listController then
            local _, row
            for _, row in ipairs(page.listController.rows) do
                if row.displayedMember and row.actionPanel:IsVisible() and row.details then RosterManagement.BindMemberDetails(row, row.displayedMember) end
            end
        end
    end
    watcher:SetScript("OnEvent", function() Refresh(false) end)
    watcher:SetScript("OnShow", function() watcher:RegisterEvent("GUILD_ROSTER_UPDATE"); watcher:RegisterEvent("PLAYER_GUILD_UPDATE"); Refresh(true) end)
    watcher:SetScript("OnHide", function() watcher:UnregisterEvent("GUILD_ROSTER_UPDATE"); watcher:UnregisterEvent("PLAYER_GUILD_UPDATE") end)
    page.permissionWatcher = watcher
end
