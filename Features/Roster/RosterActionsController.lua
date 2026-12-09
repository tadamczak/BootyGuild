local Booty = BootyGuild
local RosterManagement = Booty.Modules.RosterManagement
local IsRosterVisible = RosterManagement.IsVisible
local guildControlOwner, guildControlWindow
local observedGuildControls = setmetatable({}, { __mode = "k" })

local function ObserveGuildControl(window)
    if guildControlWindow ~= window then
        guildControlOwner, guildControlWindow = nil, window
    end
    if observedGuildControls[window] then return end
    observedGuildControls[window] = true
    local onHide = window:GetScript("OnHide")
    window:SetScript("OnHide", function()
        -- Native close releases the claim before another caller can reopen it.
        if guildControlWindow == window then guildControlOwner = nil end
        if onHide then onHide() end
    end)
end

function RosterManagement.CreateGuildActionHandler(options)
    local pendingAction
    local popupKey = options.owner and options.owner.nativeGuildTab and "BOOTY_GUILD_NATIVE_REMOVE" or "BOOTY_GUILD_REMOVE"
    local function Finish(apiFunction, verb)
        local action = pendingAction
        pendingAction = nil
        if options.isAvailable and not options.isAvailable() then return end
        if action and type(apiFunction) == "function" then
            local memberName = action.name
            if not Booty.Services.Roster.PerformMemberAction(action.action, memberName) then return end
            options.printMessage(verb .. " requested for " .. memberName .. ".")
            options.queueRefresh()
        end
    end
    StaticPopupDialogs[popupKey] = {
        bootyProjectTitle = "Remove Guild Member", bootyProjectOwner = options.owner,
        text = "%s", button1 = "Remove", button2 = "Cancel",
        OnAccept = function() Finish(GuildUninvite, "Removal") end,
        OnCancel = function() pendingAction = nil end,
        timeout = 0, whileDead = 1, hideOnEscape = 1,
    }
    return function(action, requestedMember)
        if options.isAvailable and not options.isAvailable() then return end
        if action == "refresh" then options.queueRefresh(); return end
        local data = options.getData()
        local member = requestedMember or options.findMember(data, options.getSelectedName())
        if not member or not Booty.Services.Roster.CanManage(action, member) then return end
        if action == "group" then
            Booty.Services.Roster.PerformMemberAction("group", member.name); return
        elseif action == "remove" then
            pendingAction = { name = member.name, action = action }
            Booty.UI.ComponentsAPI.ShowOpaquePopup(popupKey, "Remove " .. member.name .. " from the guild?")
            return
        end
        if action == "promote" or action == "demote" then
            if Booty.Services.Roster.PerformMemberAction(action,member.name) then
                options.printMessage((action=="promote" and "Promotion" or "Demotion").." requested for "..member.name..".")
                options.queueRefresh()
            end
        end
    end, function()
        pendingAction = nil
        Booty.UI.ComponentsAPI.HideOpaquePopup(popupKey)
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
    if not IsRosterVisible(page) or not member or not service.CanManage(key) then return end
    if not page.noteEditor then
        page.noteEditor = RosterManagement.CreateNoteEditor(page, function(value)
            if not IsRosterVisible(page) or not page.noteEditor:IsShown() then return false end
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
    local page = row.controller.page or row:GetParent()
    if not IsRosterVisible(page) or not row.displayedMember then return end
    if not page.memberMenu then
        page.memberMenu = RosterManagement.CreateMemberMenu(page, function(action)
            if not IsRosterVisible(page) then return end
            local name = page.contextMemberName
            if not name then return end
            if action == "report" then
                if not page.memberReport then
                    page.memberReport = RosterManagement.CreateMemberReport(page, function(reason)
                        if not IsRosterVisible(page) or not page.memberReport:IsShown() then return false end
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

local function Available(page)
    return not page.isAvailable or page.isAvailable()
end

function RosterManagement.SaveGuildInformation(value, page)
    if page and (not Available(page) or not page.guildInfoEditor:IsShown()) then return false end
    Booty.Services.GuildInformation.SetInformation(value)
end

function RosterManagement.SaveGuildMessage(page, value)
    if not Available(page) or not page.guildMotdEditor:IsShown() then return false end
    return Booty.Services.GuildInformation.SetMessage(value, page.nativeGuildTab)
end

function RosterManagement.BindGuildControls(page, controls)
    function controls.OpenGMOTD()
        if not Available(page) then return false end
        if page.nativeGuildTab and not Booty.Services.Roster.CanManage("motd") then return false end
        page.guildMotdEditor:Open(Booty.Services.GuildInformation.GetMessage(""))
        return true
    end
    function controls.OpenGuildInformation()
        if not Available(page) then return false end
        page.guildInfoEditor:Open(Booty.Services.GuildInformation.GetInformation())
        return true
    end
    function controls.OpenAddMember()
        if not Available(page) then return false end
        if not Booty.Services.Roster.CanInviteMember() then return false end
        if page.guildInviteDialog and page.guildInviteDialog:IsShown() then
            page.inviteRequest = nil; page.guildInviteDialog:Hide(); return true
        end
        if not page.guildInviteDialog then
            page.guildInviteDialog = RosterManagement.CreateInviteDialog(page)
        end
        local dialog = page.guildInviteDialog
        local request = {}
        page.inviteRequest = request
        dialog:Open("Character name", function()
            if page.inviteRequest ~= request or not Available(page) then return end
            page.inviteRequest = nil
            Booty.Services.Roster.InviteMember(dialog.memberName:GetText())
        end, function()
            if page.inviteRequest == request then page.inviteRequest = nil end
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
        if not Available(page) then return end
        if not Booty.Services.Roster.CanManage("control") then return end
        if GuildControlPopupFrame then
            local window = GuildControlPopupFrame
            ObserveGuildControl(window)
            if window:IsVisible() then
                guildControlOwner = nil
                window:Hide()
            else
                guildControlOwner = page
                window:Show()
            end
        elseif type(GuildControlPopupFrame_Toggle) == "function" then
            GuildControlPopupFrame_Toggle()
            if GuildControlPopupFrame and GuildControlPopupFrame:IsVisible() then
                ObserveGuildControl(GuildControlPopupFrame)
                guildControlOwner = page
            end
        end
    end)

end

-- Both explicit view Hide and inherited parent hide use the same owner cleanup.
-- Clear action context before hiding controls so delayed callbacks are inert.
function RosterManagement.CloseMemberDialogs(page)
    page.noteTarget, page.reportMemberName, page.contextMemberName, page.inviteRequest = nil, nil, nil, nil
    if page.cancelMemberAction then page.cancelMemberAction() end
    local _, key
    for _, key in ipairs({"memberMenu", "memberReport", "noteEditor", "guildInfoEditor", "guildMotdEditor", "guildInviteDialog", "detailsWindow"}) do
        if page[key] then page[key]:Hide() end
    end
    if guildControlOwner == page then
        local window = guildControlWindow
        guildControlOwner = nil
        if window then window:Hide() end
    end
end

function RosterManagement.CloseMemberNote(page, row)
    if page.noteTarget and page.noteTarget.row == row and page.noteEditor then
        page.noteEditor:Hide(); page.noteTarget = nil
    end
end
