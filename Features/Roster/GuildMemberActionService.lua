local RosterService = BootyGuild.Services.Roster

local function GuildInviteAPI()
    -- The original 1.12 guild popup uses GuildInviteByName.
    if type(GuildInviteByName) == "function" then return GuildInviteByName end
    if type(GuildInvite) == "function" then return GuildInvite end
end

function RosterService.CanInviteMember()
    return RosterService.CanManage("invite") and GuildInviteAPI() ~= nil
end

function RosterService.InviteMember(name)
    if type(name) ~= "string" then return false end
    name = string.gsub(string.gsub(name, "^%s+", ""), "%s+$", "")
    if name == "" or not RosterService.CanManage("invite") then return false end
    local invite = GuildInviteAPI()
    if not invite then return false end
    invite(name)
    return true
end

function RosterService.FindLiveMember(name)
    return BootyLib.GuildDirectory.FindLive(name)
end

function RosterService.PerformMemberAction(action, name, value)
    local index, member = RosterService.FindLiveMember(name)
    if not index or not RosterService.CanManage(action, member) then return false end
    if action == "publicNote" and type(GuildRosterSetPublicNote) == "function" then GuildRosterSetPublicNote(index, string.sub(value or "", 1, 31))
    elseif action == "officerNote" and type(GuildRosterSetOfficerNote) == "function" then GuildRosterSetOfficerNote(index, string.sub(value or "", 1, 31))
    elseif action == "promote" and type(GuildPromoteByName) == "function" then GuildPromoteByName(name)
    elseif action == "demote" and type(GuildDemoteByName) == "function" then GuildDemoteByName(name)
    elseif action == "remove" and type(GuildUninvite) == "function" then GuildUninvite(name)
    elseif action == "group" and type(InviteByName) == "function" then InviteByName(name)
    elseif action == "whisper" and type(ChatFrame_SendTell) == "function" then ChatFrame_SendTell(name)
    else return false end
    return true
end

function RosterService.PerformSocialAction(action, name, reason)
    if not name or name == "" or (name == UnitName("player") and action ~= "target") then return false end
    if action == "whisper" and type(ChatFrame_SendTell) == "function" then ChatFrame_SendTell(name)
    elseif action == "group" and type(InviteByName) == "function" then InviteByName(name)
    elseif action == "target" and type(TargetByName) == "function" then TargetByName(name, true)
    elseif action == "ignore" and type(AddIgnore) == "function" then AddIgnore(name)
    elseif action == "report" and reason and string.find(reason, "%S") and type(NewGMTicket) == "function" then
        NewGMTicket("Player report: " .. name .. "\n" .. reason)
    else return false end
    return true
end
