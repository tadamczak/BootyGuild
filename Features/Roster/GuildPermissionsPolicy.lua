local RosterService = BootyGuild.Services.Roster

local function Allowed(api)
    if type(api) ~= "function" then return false end
    local value = api()
    return value ~= nil and value ~= false and value ~= 0
end

-- The visible management watcher compares this fixed tuple before laying out
-- controls. Reading permission changes does not allocate a state/fingerprint.
function RosterService.ReadManagementState()
    local flags = 0
    if Allowed(IsGuildLeader) then flags = flags + 1 end
    if Allowed(CanGuildInvite) then flags = flags + 2 end
    if Allowed(CanEditPublicNote) then flags = flags + 4 end
    local canEditOfficer = Allowed(CanEditOfficerNote)
    if canEditOfficer then flags = flags + 8 end
    if Allowed(CanViewOfficerNote) or canEditOfficer then flags = flags + 16 end
    if Allowed(CanGuildPromote) then flags = flags + 32 end
    if Allowed(CanGuildDemote) then flags = flags + 64 end
    if Allowed(CanGuildRemove) then flags = flags + 128 end
    local playerRank, rankCount, playerName
    if type(GetGuildInfo) == "function" then local _, _, rank = GetGuildInfo("player"); playerRank = tonumber(rank) end
    if type(GuildControlGetNumRanks) == "function" then rankCount = tonumber(GuildControlGetNumRanks()) end
    if type(UnitName) == "function" then playerName = UnitName("player") end
    return flags, playerRank, rankCount, playerName
end

function RosterService.CanManage(action, member)
    if action == "motd" then return Allowed(CanEditMOTD) end
    if action == "control" then return Allowed(IsGuildLeader) end
    if action == "invite" then return Allowed(CanGuildInvite) end
    if action == "publicNote" then return Allowed(CanEditPublicNote) end
    if action == "officerNote" then return Allowed(CanEditOfficerNote) end
    if action == "viewOfficerNote" then return Allowed(CanViewOfficerNote) or Allowed(CanEditOfficerNote) end
    if not member or not member.name then return false end
    if action == "whisper" or action == "group" then return member.online and member.name ~= UnitName("player") end
    local _, _, playerRank = GetGuildInfo("player")
    local rank = tonumber(member.rankIndex)
    if not rank or not playerRank or rank <= playerRank or member.name == UnitName("player") then return false end
    if action == "promote" then return Allowed(CanGuildPromote) and rank > playerRank + 1 end
    if action == "demote" then return Allowed(CanGuildDemote) and type(GuildControlGetNumRanks) == "function" and rank < GuildControlGetNumRanks() - 1 end
    if action == "remove" then return Allowed(CanGuildRemove) end
    return false
end
