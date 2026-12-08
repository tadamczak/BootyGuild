local Information = {}
BootyGuild.Services.GuildInformation = Information

function Information.GetInformation()
    return type(GetGuildInfoText) == "function" and GetGuildInfoText() or ""
end

function Information.GetMessage(fallback)
    return type(GetGuildRosterMOTD) == "function" and GetGuildRosterMOTD() or fallback
end

function Information.SetInformation(value)
    if type(SetGuildInfoText) == "function" then SetGuildInfoText(value) end
end

function Information.SetMessage(value, native)
    -- Preserve the existing native-tab gate; the standalone editor relies on
    -- the client's permissions. This extraction does not change either policy.
    if native and not BootyGuild.Services.Roster.CanManage("motd") then return false end
    if type(GuildSetMOTD) == "function" then GuildSetMOTD(value) end
end
