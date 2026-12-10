local Guild = BootyGuild
local Controller = Guild.Controller
local function Available() return Controller.IsAvailable() end
local function MenuEntry(text,icon,action,enabled,children) return {text=text,icon=icon,action=action,enabled=enabled,children=children} end

function Guild.GetQuickMenu(host)
    local available=Available()
    local function Open(id) return function() if Available() then host.OpenView(id) end end end
    local function GuildAction(key)
        return function()
            if not Available() then return false end
            local view=host.GetView("roster")
            if view and view.controls and view.controls[key] then return view.controls[key]() end
            return false
        end
    end
    local children={
        MenuEntry("Set GMOTD","rules",GuildAction("OpenGMOTD"),available),
        MenuEntry("Guild Stats","guild_stats",Open("statistics"),available),
        MenuEntry("Guild info","info",GuildAction("OpenGuildInformation"),available),
    }
    local entries={MenuEntry("Guild","roster",Open("roster"),available,children)}
    if not host.integrated then table.insert(entries,MenuEntry("Guild Stats","guild_stats",Open("statistics"),available)) end
    return entries
end

function Guild.GetProfilingTargets()
    local D = BootyLib.Diagnostics
    local descriptor = D.CreateProfilingDescriptor(Guild.version,
        "Guild event dispatch, roster scans, roster refresh and statistics layout. Targets are inspected at Start; unopened views are not initialized.")
    local service = Guild.Services.Roster
    D.AddProfilingFunction(descriptor, Controller, "HandleEvent", "Guild events", false, 2, 0)
    D.AddProfilingFunction(descriptor, service, "BuildSnapshot", "Roster snapshot")
    D.AddProfilingFunction(descriptor, service, "StepSnapshot", "Roster snapshot step", false, 3, 3)
    D.AddProfilingFunction(descriptor, service, "FinishSnapshot", "Roster snapshot finish")
    -- The staged scan retains callbacks at initialization; wrap its actual
    -- callable slots as well as direct service entry points.
    local runtime = Controller.GetRuntime and Controller.GetRuntime()
    local scan = runtime and runtime.scan
    if scan then
        D.AddProfilingFunction(descriptor, scan, "startSnapshot", "Staged roster scan start")
        D.AddProfilingFunction(descriptor, scan, "stepSnapshot", "Staged roster scan step")
        D.AddProfilingFunction(descriptor, scan, "finishSnapshot", "Staged roster scan finish")
    end
    D.AddProfilingFunction(descriptor, Guild.Modules.RosterManagement, "RefreshView", "Roster refresh")
    D.AddProfilingFunction(descriptor, Guild.Modules.GuildStatistics, "Layout", "Statistics layout")
    return descriptor
end
function Guild.GetDatabaseStatistics()
    return {collections = {
        {id = "rosterMembers", label = "Stored roster members", path = {"rosterData", "members"}, unit = "Members", valueType = "table", emptyWhenMissing = true},
        {id = "guilds", label = "Historical guild records", path = {"guilds"}, unit = "Records", valueType = "table", emptyWhenMissing = true},
    }}
end

Guild.Product={
    id="guild",name="BootyGuild",version=Guild.version,apiVersion=1,namespace=Guild,
    Initialize=Controller.Initialize,
    OnHostReady=Controller.Initialize,
    GetDatabase=Guild.Database.Ensure,GetProfilingTargets=Guild.GetProfilingTargets,GetDatabaseStatistics=Guild.GetDatabaseStatistics,
    views={
        {id="roster",label="Guild",icon="roster",create=Controller.CreateRoster,IsAvailable=Available},
        {id="statistics",label="Guild Statistics",icon="guild_stats",create=Controller.CreateStatistics,IsAvailable=Available},
    },
    GetQuickMenu=Guild.GetQuickMenu,GetSettings=Guild.GetSettings,
    BeginSettingsBatch=Controller.BeginSettingsBatch,EndSettingsBatch=Controller.EndSettingsBatch,
    OnSettingsProfileApplied=Controller.OnSettingsProfileApplied,
    Stop=Controller.Stop,Start=Controller.Start,IsBusy=Controller.IsBusy,
    GetGuildDirectoryDemand=Controller.IsBusy,
}
BootyLib.RegisterProduct(Guild.Product)
