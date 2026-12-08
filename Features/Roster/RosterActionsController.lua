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

function RosterManagement.OpenNoteEditor(row, key)
    local page, service = row.controller.page or row:GetParent(), Booty.Services.Roster
    local member = row.displayedMember
    if not member or not service.CanManage(key) then return end
    if not page.noteEditor then
        page.noteEditor = RosterManagement.CreateNoteEditor(page, function(value)
            local target = page.noteTarget
            if not target or not service.PerformMemberAction(target.key, target.name, value) then
                page.noteEditor:SetMessage("You cannot edit this note.", true); return false
            end
            target.member[target.key] = value
            if target.row.displayedMember == target.member then
                RosterManagement.BindMemberDetails(target.row, target.member)
                target.row.notes:SetText(target.member.publicNote or "")
            end
            if target.row.controller.onAction then target.row.controller.onAction("refresh") end
            return true
        end)
    end
    page.noteTarget = { name = member.name, member = member, row = row, key = key }
    page.noteEditor.title:SetText(key == "publicNote" and "Set Player Note" or "Set Officer Note")
    page.noteEditor:Open(member[key] or ""); page.noteEditor:BringToFront(600)
end

function RosterManagement.OpenMemberMenu(row)
    local page = row:GetParent()
    if not page.memberMenu then
        page.memberMenu = RosterManagement.CreateMemberMenu(page, function(action)
            local name = page.contextMemberName
            if action == "report" then
                if not page.memberReport then
                    page.memberReport = RosterManagement.CreateMemberReport(page, function(reason)
                        if Booty.Services.Roster.PerformSocialAction("report", page.reportMemberName, reason) then page.memberReport:Hide()
                        else page.memberReport:SetMessage("Enter a reason; reporting requires GM ticket support.", true); return false end
                    end)
                end
                page.reportMemberName = name
                page.memberReport:Open(""); page.memberReport:BringToFront(600); page.memberReport:SetMessage("Report " .. name .. ": describe the issue for a GM.", false)
            else Booty.Services.Roster.PerformSocialAction(action, name) end
        end)
    end
    page.memberMenu.title:SetText(row.displayedMember.name)
    page.contextMemberName = row.displayedMember.name
    page.memberMenu:Open(row)
end

function RosterManagement.SaveGuildInformation(value)
    Booty.Services.GuildInformation.SetInformation(value)
end

function RosterManagement.SaveGuildMessage(page, value)
    return Booty.Services.GuildInformation.SetMessage(value, page.nativeGuildTab)
end

function RosterManagement.BindGuildControls(page, controls)
    function controls.OpenGMOTD()
        if page.nativeGuildTab and not Booty.Services.Roster.CanManage("motd") then return false end
        page.guildMotdEditor:Open(Booty.Services.GuildInformation.GetMessage(""))
        return true
    end
    function controls.OpenGuildInformation()
        page.guildInfoEditor:Open(Booty.Services.GuildInformation.GetInformation())
        return true
    end
    function controls.OpenAddMember()
        if not Booty.Services.Roster.CanInviteMember() then return false end
        if page.guildInviteDialog and page.guildInviteDialog:IsShown() then
            page.guildInviteDialog:Hide(); return true
        end
        if not page.guildInviteDialog then
            page.guildInviteDialog = RosterManagement.CreateInviteDialog(page)
        end
        local dialog = page.guildInviteDialog
        dialog:Open("Character name", function()
            Booty.Services.Roster.InviteMember(dialog.memberName:GetText())
        end)
        dialog.label:SetHeight(18); dialog:SetHeight(128)
        dialog.memberName:SetText(""); dialog.memberName:SetFocus()
        return true
    end
    function controls.GetQuickState()
        return { gmotd = true, guildInformation = true, addMember = Booty.Services.Roster.CanInviteMember() }
    end
    page.guildInfoButton:SetScript("OnClick", controls.OpenGuildInformation)
    page.guildAddButton:SetScript("OnClick", controls.OpenAddMember)
    page.guildControlButton:SetScript("OnClick", function()
        if not Booty.Services.Roster.CanManage("control") then return end
        if GuildControlPopupFrame then
            if GuildControlPopupFrame:IsVisible() then GuildControlPopupFrame:Hide()
            else GuildControlPopupFrame:Show();page.ownsGuildControl=true end
        elseif type(GuildControlPopupFrame_Toggle)=="function" then GuildControlPopupFrame_Toggle() end
    end)

end

function RosterManagement.CloseMemberNote(page, row)
    if page.noteTarget and page.noteTarget.row == row and page.noteEditor then
        page.noteEditor:Hide(); page.noteTarget = nil
    end
end
