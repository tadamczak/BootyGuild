local Guild = BootyGuild
local UI, Roster = Guild.UI.ComponentsAPI, Guild.Modules.RosterManagement
local Scan = Guild.Core.GuildScanController
local Controller = {}
Guild.Controller = Controller
local runtime
local eventNames={"GUILD_ROSTER_UPDATE","PLAYER_GUILD_UPDATE","PLAYER_ENTERING_WORLD"}
local function Message(value,fallback)
    if type(value)=="table" then value=value.message or value.code end
    return tostring(value or fallback or "BootyGuild operation failed.")
end
local function RegisterEvents()
    for _,name in ipairs(eventNames) do runtime.events:RegisterEvent(name) end
end
local function ResumeEvents()
    RegisterEvents()
    runtime.stopped=false
    runtime.nativeGuildTab:Sync()
end

local function GuildPromptOwner()
    if runtime and runtime.nativeGuildTab and runtime.nativeGuildTab:IsVisible() then return FriendsFrame end
    local host = runtime and runtime.host
    return host and (host.windows and host.windows.roster or host.window)
end

local function WrapOperations()
    local diagnostics = Guild.Diagnostics
    if not diagnostics or not diagnostics.Wrap then return end
    local service = Guild.Services.Roster
    service.BuildSnapshot = diagnostics.Wrap("Guild roster scan", service.BuildSnapshot, 1)
    service.StepSnapshot = diagnostics.Wrap("Guild roster scan step", service.StepSnapshot, 3)
    service.FinishSnapshot = diagnostics.Wrap("Guild roster scan finish", service.FinishSnapshot, 2)
    Roster.RefreshView = diagnostics.Wrap("Roster refresh", Roster.RefreshView, 6)
end

local function Print(message)
    if runtime and runtime.host and runtime.host.Print then runtime.host.Print(message)
    elseif DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("BootyGuild: "..tostring(message)) end
end

local function ReloadGuildExport()
    local shared = BootyLib.Core and BootyLib.Core.Runtime
    if not shared or type(shared.CanReload) ~= "function" then Print("Reload guard is unavailable.");return false end
    local ok, ready, reason = pcall(shared.CanReload)
    if not ok or ready~=true then
        local failure=reason
        if not ok then failure=ready end
        Print(Message(failure,"Reload is currently blocked."));return false
    end
    local reload = type(ReloadUI)=="function" and ReloadUI or type(ConsoleExec)=="function" and ConsoleExec
    if not reload then Print("Reload is unavailable.");return false end
    local success, result
    if reload==ReloadUI then success,result=pcall(reload) else success,result=pcall(reload,"reloadui") end
    if not success or result==false or result==0 then Print(Message(not success and result or nil,"Reload failed."));return false end
    return true
end

local function CurrentData()
    local _, name, realm = Guild.Database.GetGuildIdentity()
    if not name or not Guild.Services.Roster.IsInGuild() then return nil, name end
    local data = Guild.Database.GetRosterData()
    if data and (data.guildName ~= name or data.realmName and data.realmName ~= realm) then data = nil end
    return data, name
end

function Controller.IsAvailable()
    if runtime and runtime.stopped then return false, "BootyGuild is stopped." end
    if not Guild.Services.Roster.IsInGuild() then return false, "Join a guild to open Guild." end
    return true
end

local function StopProgress()
    for _, view in pairs(runtime.views) do if view.StopProgress then view:StopProgress() end end
end

local function Complete(snapshot)
    if not Scan.IsPending(runtime.scan) or not snapshot then return false end
    local mode = Scan.GetMode(runtime.scan)
    if not Guild.Database.StoreRosterSnapshot(snapshot) then return false end
    Scan.Finish(runtime.scan)
    StopProgress()
    for key, view in pairs(runtime.views) do
        if key ~= "statistics" and view.OnScanComplete then view:OnScanComplete() end
    end
    local statistics = runtime.views.statistics
    if statistics then statistics:OnScanComplete() end
    if mode == "reload" then UI.ShowOpaquePopup("BOOTY_GUILD_RELOAD")
    elseif mode ~= "quiet" then Print("Guild data loaded successfully. Members: "..Guild.Database.CountRosterMembers()..".") end
    Scan.ClearOrigin(runtime.scan)
    return true
end

local function ScanFailed()
    StopProgress()
    local statistics = runtime.views.statistics
    for key, view in pairs(runtime.views) do
        if key ~= "statistics" and view.OnScanFailed then view:OnScanFailed() end
    end
    if statistics then statistics:OnScanFailed() end
    Scan.ClearOrigin(runtime.scan)
    Print("Guild scan could not finish. Join a guild and try again.")
end

function Controller.RequestScan(mode)
    if not Controller.IsAvailable() then Print("Join a guild to scan guild data.");return false end
    return Scan.Request(runtime.scan,mode)
end

function Controller.RequestShared(origin)
    if not Controller.IsAvailable() then return false end
    if not Scan.RequestShared(runtime.scan,origin) then return false end
    local statistics = runtime.views.statistics
    for key, view in pairs(runtime.views) do
        if key ~= "statistics" and view.OnSharedScanStarted then view:OnSharedScanStarted() end
    end
    if statistics then statistics:OnSharedScanStarted() end
    return true
end

function Controller.Initialize(host)
    if runtime then
        if runtime.cleanupPending then return false,"BootyGuild cleanup is incomplete. Retry Stop before resuming." end
        if host then runtime.host=host end
        if runtime.initialized then
            if runtime.stopped then return Controller.Start() end
            return true
        end
    else
        if not Guild.Database.Ensure() then return false end
        runtime = {views={},host=host,stopped=true}
    end
    if not runtime.operationsWrapped then WrapOperations();runtime.operationsWrapped=true end
    if not runtime.scan then runtime.scan = Scan.Create({
        isInGuild=Guild.Services.Roster.IsInGuild,
        requestRoster=function() BootyLib.GuildDirectory.Request(true) end,
        printMessage=Print,
        startSnapshot=Guild.Services.Roster.StartSnapshot,
        stepSnapshot=Guild.Services.Roster.StepSnapshot,
        finishSnapshot=Guild.Services.Roster.FinishSnapshot,
        cancelSnapshot=Guild.Services.Roster.CancelSnapshot,
        tryComplete=Complete,
        onStart=function(_,controller)
            for _,view in pairs(runtime.views) do
                if view.OnScanStarted then view:OnScanStarted(controller.startedAt) end
            end
        end,
        onFailure=ScanFailed,
    }) end
    runtime.events=runtime.events or UI.CreateContainer("BootyGuildEventFrame",UIParent)
    runtime.events:SetScript("OnEvent",function() Controller.HandleEvent(event,arg1) end)
    RegisterEvents()
    StaticPopupDialogs.BOOTY_GUILD_RELOAD = {
        bootyProjectTitle="Export guild roster",bootyProjectOwner=GuildPromptOwner,text="The guild roster scan is complete. Reload the UI now to write it to disk?",
        button1="Reload now",button2="Later",
        OnAccept=ReloadGuildExport,
        OnCancel=function() Print("Guild data remains in memory. Use /reload before closing the game to save it.") end,
        timeout=0,whileDead=1,hideOnEscape=1,
    }
    runtime.initialized,runtime.stopped=true,false
    runtime.nativeGuildTab = Guild.Modules.NativeGuildTab.Create({
        isEnabled=function() return not runtime.stopped and Guild.Database.GetSetting("useBootyGuildTab") == true and Controller.IsAvailable() end,
        createView=function(parent) return Controller.CreateRoster(parent,nil,"nativeRoster") end,
        openSettings=function() if runtime.host and runtime.host.OpenSettings then return runtime.host.OpenSettings() end end,
    })
    runtime.nativeGuildTab:Sync()
    return true
end

function Controller.HandleEvent(name,unit)
    if not runtime or runtime.stopped then return end
    if name == "GUILD_ROSTER_UPDATE" then
        Scan.HandleRosterUpdate(runtime.scan)
        for _, view in pairs(runtime.views) do
            if view.OnRosterUpdate then view:OnRosterUpdate(Scan.IsPending(runtime.scan)) end
        end
    elseif name == "PLAYER_GUILD_UPDATE" and (unit==nil or unit=="player") then
        if not Guild.Services.Roster.IsInGuild() then
            Scan.Finish(runtime.scan);StopProgress()
            for _,view in pairs(runtime.views) do view:Hide() end
        end
        runtime.nativeGuildTab:Sync()
    elseif name == "PLAYER_ENTERING_WORLD" then Scan.CancelLive(runtime.scan);runtime.nativeGuildTab:Sync() end
end

local function FeatureContext()
    return {
        getData=CurrentData,printMessage=Print,isAvailable=Controller.IsAvailable,
        requestScan=Controller.RequestScan,requestSharedScan=Controller.RequestShared,
        requestLiveScan=function() return not runtime.stopped and Scan.QueueLive(runtime.scan) end,
        cancelLiveScan=function(origin)
            -- The two roster hosts share a worker. Query the feature's public
            -- demand instead of examining another view's private controller.
            for _, view in pairs(runtime.views) do
                if view ~= origin and view.HasLiveTracking and view:HasLiveTracking() then return false end
            end
            return Scan.CancelLive(runtime.scan)
        end,
        queueRefresh=function() Scan.Queue(runtime.scan) end,
    }
end
function Controller.CreateRoster(parent,host,viewKey)
    Controller.Initialize(host)
    local view=Guild.Features.RosterController.Create(parent,host,FeatureContext(),viewKey)
    runtime.views[viewKey or "roster"]=view
    return view
end
function Controller.CreateStatistics(parent,host)
    Controller.Initialize(host)
    local view=Guild.Features.StatisticsController.Create(parent,host,FeatureContext())
    runtime.views.statistics=view
    return view
end

function Controller.SettingsChanged(key)
    if not runtime then return end
    if (runtime.settingsBatchDepth or 0) > 0 then runtime.settingsBatchDirty=true;return end
    for _,view in pairs(runtime.views) do
        if view.OnSettingsChanged then view:OnSettingsChanged(key,not runtime.stopped) end
    end
    if key=="useBootyGuildTab" or key=="useBootyGuildLogo" or key=="rosterLiveTrackingEnabled" then runtime.nativeGuildTab:Sync() end
    local statistics=runtime.views.statistics
    if statistics then statistics:Refresh() end
end

function Controller.BeginSettingsBatch()
    if runtime then runtime.settingsBatchDepth=(runtime.settingsBatchDepth or 0)+1 end
end
function Controller.EndSettingsBatch(success)
    if not runtime then return end
    runtime.settingsBatchDepth=math.max(0,(runtime.settingsBatchDepth or 0)-1)
    if runtime.settingsBatchDepth==0 then
        local dirty=runtime.settingsBatchDirty;runtime.settingsBatchDirty=nil
        if success~=false and dirty then Controller.SettingsChanged("rosterLiveTrackingEnabled") end
    end
end
function Controller.OnSettingsProfileApplied()
    Controller.SettingsChanged("rosterLiveTrackingEnabled")
end

function Controller.Stop()
    if not runtime then return true end
    runtime.stopped=true
    local failures={}
    local function Attempt(callback,owner)
        local ok,result,reason=pcall(callback,owner)
        if not ok or result==false then table.insert(failures,Message(reason or result,"BootyGuild cleanup refused.")) end
    end
    if runtime.scan then Attempt(Scan.Finish,runtime.scan);Attempt(Scan.ClearOrigin,runtime.scan) end
    if runtime.events then Attempt(runtime.events.UnregisterAllEvents,runtime.events) end
    if runtime.nativeGuildTab then Attempt(runtime.nativeGuildTab.Sync,runtime.nativeGuildTab) end
    for _,view in pairs(runtime.views) do
        if view.StopProgress then Attempt(view.StopProgress,view) end
        if view.Hide then Attempt(view.Hide,view) end
    end
    runtime.cleanupPending=table.getn(failures)>0 or nil
    if runtime.cleanupPending then return false,table.concat(failures," ") end
    return true
end

function Controller.Start()
    if not runtime or not runtime.initialized then return Controller.Initialize() end
    if runtime.cleanupPending then return false,"BootyGuild cleanup is incomplete. Retry Stop before resuming." end
    local called,failure=pcall(ResumeEvents)
    if not called then
        local cleaned,reason=Controller.Stop()
        failure=Message(failure)
        if not cleaned then failure=failure.." Resume cleanup failed: "..reason end
        return false,failure
    end
    return true
end

function Controller.IsBusy() return runtime and runtime.scan and Scan.IsPending(runtime.scan) or false end
function Controller.GetRuntime() return runtime end
