local Guild = BootyGuild
local UI = Guild.UI.ComponentsAPI
local Roster = Guild.Modules.RosterManagement
local Scan = Guild.Core.GuildScanController
local Factory = {}
Guild.Features = Guild.Features or {}
Guild.Features.RosterController = Factory
local function IsRoster(key) return key == "roster" or key == "nativeRoster" end

local function NewPage(parent,host)
    local page=UI.CreateContainer(nil,parent)
    page:SetAllPoints(parent);page.host=host
    return page
end

local function Progress(page)
    local progress=UI.ProgressBar.Create(page,280,16)
    progress:SetPoint("CENTER",page,"CENTER",0,0)
    progress:SetFrameLevel(page:GetFrameLevel()+20)
    return progress
end

function Factory.Create(parent,host,context,viewKey)
    local Controller,runtime,CurrentData,Print=context.controller,context.runtime,context.getData,context.printMessage
    viewKey = viewKey or "roster"
    local page=NewPage(parent,host)
    page.nativeGuildTab = viewKey == "nativeRoster"
    page.rosterSettings=Guild.Database.GetRosterSettings(page.nativeGuildTab,{})
    local shell=Roster.CreateShell(page,parent)
    local controls=Roster.CreateGuildControls(page)
    controls.exportButton:Hide()
    local filter=Roster.CreateFilterView(page)
    local selectedClasses,selectedRanks,visibleMembers={},{},{}
    local sortKey=page.rosterSettings.rosterSortKey or "rank"
    if sortKey=="none" then sortKey=nil end
    local ascending=page.rosterSettings.rosterSortAscending~=false
    local selectedName,renderer,requestAction,view
    local function Refresh(reset)
        local data,name=CurrentData()
        if not page:IsVisible() then Roster.InvalidateView(renderer,reset);return end
        page.rosterSettings=Guild.Database.GetRosterSettings(page.nativeGuildTab,page.rosterSettings)
        sortKey=page.rosterSettings.rosterSortKey
        if sortKey=="none" then sortKey=nil end
        ascending=page.rosterSettings.rosterSortAscending~=false
        Guild.Diagnostics.Count("uiRefreshes")
        Roster.RefreshView(renderer,data,name,reset,sortKey,selectedName)
    end
    local list=Roster.MountList(page,filter,{
        selectedClasses=selectedClasses,selectedRanks=selectedRanks,rowHeight=page.nativeGuildTab and 16 or 20,
        getUniqueValues=Guild.Services.Roster.GetUniqueMemberValues,
        refreshFilters=function() Refresh(false) end,
        onSort=function(key)
            if sortKey~=key then sortKey=key;ascending=true elseif ascending then ascending=false else sortKey=nil;ascending=true end
            Guild.Database.SetSetting(Guild.Database.RosterSettingKey("rosterSortKey",page.nativeGuildTab),sortKey or "none")
            Guild.Database.SetSetting(Guild.Database.RosterSettingKey("rosterSortAscending",page.nativeGuildTab),ascending);Refresh(true)
        end,
        onAction=function(action,member) requestAction(action,member) end,
        onSelect=function(member) if selectedName==member.name then selectedName=nil else selectedName=member.name end;Refresh(false) end,
        isSelected=function(member) return selectedName==member.name end,
    })
    Roster.BuildLayoutControls(page,shell,filter,controls)
    Roster.MountControllers(page,{
        guildControls=controls,contentPanel=parent,sortHint=filter.sortHint,
        startSharedScan=Controller.RequestShared,requestScan=Controller.RequestScan,printMessage=Print,
        buildSnapshot=Guild.Services.Roster.BuildSnapshot,storeSnapshot=Guild.Services.Roster.StoreSnapshot,
        requestLiveScan=function() return not runtime.stopped and Scan.QueueLive(runtime.scan) end,
        cancelLiveScan=function()
            -- Both hosts share one scan; hiding either must not cancel the other's live work.
            for key, other in pairs(runtime.views) do
                if IsRoster(key) and other.page ~= page and other.frame:IsVisible()
                    and other.page.dataController.liveTracking and Guild.Database.GetSetting("rosterLiveTrackingEnabled") then return false end
            end
            return Scan.CancelLive(runtime.scan)
        end,
        refresh=Refresh,
    })
    renderer=Roster.CreateRenderer({page=page,scanButton=controls.scanButton,statusText=shell.status,summaryText=shell.lastScan,
        searchBox=shell.searchBox,visibleMembers=visibleMembers,selectedClasses=selectedClasses,selectedRanks=selectedRanks,
        sortMembers=function(a,b) return Roster.CompareMembers(a,b,sortKey,ascending) end,
        getLowestRankIndex=Guild.Services.Roster.GetLowestRankIndex,
        getMotd=function() return type(GetGuildRosterMOTD)=="function" and GetGuildRosterMOTD() or "Guild Message of the Day" end,
    })
    requestAction=Roster.CreateGuildActionHandler({
        owner=page,
        getData=CurrentData,getSelectedName=function() return selectedName end,
        findMember=Guild.Services.Roster.FindMember,
        queueRefresh=function() Scan.Queue(runtime.scan) end,printMessage=Print,
    })
    Roster.AttachInteractions({page=page,exportButton=controls.exportButton,searchBox=shell.searchBox,listController=list,
        contentPanel=parent,ensureDatabase=Guild.Database.Ensure,requestScan=Controller.RequestScan,
        clearSelection=function() selectedName=nil end,refresh=Refresh,
    })
    view=Roster.CreateLifecycle(page,page.dataController,Refresh)
    local show,hide=view.Show,view.Hide
    function view:Show()
        local available,message=Controller.IsAvailable()
        if not available then Print(message);return false end
        show(self);return true
    end
    function view:Hide()
        hide(self)
        if page.ownsGuildControl and GuildControlPopupFrame then GuildControlPopupFrame:Hide();page.ownsGuildControl=nil end
        for _,key in ipairs({"guildInfoEditor","guildMotdEditor","guildInviteDialog","detailsWindow"}) do if page[key] then page[key]:Hide() end end
        UI.ProgressBar.Stop(self.progress)
    end
    view.frame,view.page,view.controls,view.progress=page,page,controls,Progress(page)
    runtime.views[viewKey]=view
    Roster.SetReady(page.dataController,CurrentData()~=nil)
    page:Hide()
    return view
end
