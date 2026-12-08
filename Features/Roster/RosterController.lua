local Guild = BootyGuild
local UI = Guild.UI.ComponentsAPI
local Roster = Guild.Modules.RosterManagement
local Factory = {}
Guild.Features = Guild.Features or {}
Guild.Features.RosterController = Factory

local Booty, RosterManagement = Guild, Roster
local IsRosterVisible = Roster.IsVisible

function RosterManagement.CreateFilterController(options)
    local controller = {
        page = options.page,
        classToggle = options.classToggle,
        rankToggle = options.rankToggle,
        classPanel = options.classPanel,
        rankPanel = options.rankPanel,
        dismiss = options.dismiss,
        selectedClasses = options.selectedClasses,
        selectedRanks = options.selectedRanks,
        getUniqueValues = options.getUniqueValues,
        refresh = options.refresh,
        classInitialized = false,
        rankInitialized = false,
    }

    function controller:Hide()
        self.classPanel:Hide(); self.rankPanel:Hide(); self.dismiss:Hide()
    end

    function controller:Build(data)
        if self.page.filterData == data then return end
        local classes = self.getUniqueValues(data, "class")
        local ranks = self.getUniqueValues(data, "rank")
        local index
        if not self.classInitialized then
            for index = 1, table.getn(classes) do self.selectedClasses[classes[index]] = true end
            self.classInitialized = true
        end
        if not self.rankInitialized then
            for index = 1, table.getn(ranks) do self.selectedRanks[ranks[index]] = true end
            self.rankInitialized = true
        end
        Booty.UI.ComponentsAPI.FilterPanel.Refresh(self.classPanel, classes, self.selectedClasses, self.refresh)
        Booty.UI.ComponentsAPI.FilterPanel.Refresh(self.rankPanel, ranks, self.selectedRanks, self.refresh)
        self.page.filterData = data
    end

    controller.dismiss:SetScript("OnClick", function() controller:Hide() end)
    controller.classToggle:SetScript("OnClick", function()
        local show = not controller.classPanel:IsVisible()
        controller:Hide()
        if show then controller.classPanel:Show() end
    end)
    controller.rankToggle:SetScript("OnClick", function()
        local show = not controller.rankPanel:IsVisible()
        controller:Hide()
        if show then controller.rankPanel:Show() end
    end)
    options.page.filterController = controller
    return controller
end

local function OnDataScanClick()
    if this.inactive then return end
    this.dataController.startSharedScan("roster")
end

function RosterManagement.CreateDataController(options)
    local controller = options
    controller.ready = false
    controller.liveTracking = false
    options.page.dataController = controller
    options.scanButton.dataController = controller
    options.refreshButton.dataController = controller
    options.scanButton:SetScript("OnClick", OnDataScanClick)
    options.refreshButton:SetScript("OnClick", OnDataScanClick)
    return controller
end

function RosterManagement.MountControllers(page, options)
    local guildControls = options.guildControls
    RosterManagement.CreateVisibilityController({
        page = page,
        controls = page.layoutControls,
        contentPanel = options.contentPanel,
        contentShade = options.contentShade,
        sortHint = options.sortHint,
        refreshButton = guildControls.refreshButton,
        infoButton = page.guildInfoButton,
        addButton = page.guildAddButton,
        controlButton = page.guildControlButton,
        scanSaveButton = guildControls.exportButton,
    })
    return RosterManagement.CreateDataController({
        page = page,
        scanButton = guildControls.scanButton,
        refreshButton = guildControls.refreshButton,
        startSharedScan = options.startSharedScan,
        requestScan = options.requestScan,
        requestLiveScan = options.requestLiveScan,
        cancelLiveScan = options.cancelLiveScan,
        printMessage = options.printMessage,
        buildSnapshot = options.buildSnapshot,
        storeSnapshot = options.storeSnapshot,
        refresh = options.refresh,
    })
end

function RosterManagement.SetReady(controller, ready)
    controller.ready = ready and true or false
end

function RosterManagement.IsReady(controller)
    return controller.ready
end

function RosterManagement.SetRefreshPending(controller, pending)
    controller.refreshPending = pending and true or false
    controller.refreshButton:SetInactive(controller.refreshPending)
    if BootyGuildDB and BootyGuildDB.rosterLiveTrackingEnabled then controller.refreshButton:Hide() end
end

function RosterManagement.HandleGuildRosterUpdate(controller, scanCompleted, scanPending)
    if not controller.liveTracking then return false end
    if not BootyGuildDB.rosterLiveTrackingEnabled or not IsRosterVisible(controller.page) then
        RosterManagement.DeactivateDataController(controller)
        return false
    end
    if scanCompleted or scanPending or not controller.requestLiveScan then return false end
    if not controller.requestLiveScan() then return false end
    RosterManagement.SetRefreshPending(controller, true)
    return true
end

function RosterManagement.DeactivateDataController(controller)
    if controller.cancelLiveScan and controller.cancelLiveScan() then
        RosterManagement.SetRefreshPending(controller, false)
    end
    controller.liveTracking = false
    if controller.refreshButton then controller.refreshButton:SetInactive(controller.refreshPending) end
end

function RosterManagement.ActivateDataController(controller, scanAlreadyStarted)
    Booty.Database.Ensure()
    if not BootyGuildDB.rosterLiveTrackingEnabled then
        RosterManagement.DeactivateDataController(controller)
        return
    end
    controller.liveTracking = true
    if not scanAlreadyStarted then
        if controller.requestLiveScan then
            if controller.requestLiveScan() then RosterManagement.SetRefreshPending(controller, true) end
        elseif not controller.requestScan("quiet") then controller.liveTracking = false end
    end
    controller.refreshButton:SetInactive(controller.refreshPending)
    controller.refreshButton:Hide()
end

function RosterManagement.CreateLifecycle(page, dataController, refresh)
    return {
        Hide = function(self)
            RosterManagement.DeactivateDataController(dataController)
            page.filterController:Hide()
            page:Hide()
        end,
        Show = function(self)
            page:Show()
            refresh(false)
            local scanStarted = dataController.startSharedScan("roster")
            RosterManagement.ActivateDataController(dataController, scanStarted)
        end,
        Refresh = function(self) refresh(false) end,
        OnResize = function(self) refresh(false) end,
    }
end

function RosterManagement.AttachInteractions(options)
    local page = options.page
    options.exportButton:SetScript("OnClick", function() options.requestScan("reload") end)
    page.showOfflineCheck:SetScript("OnClick", function()
        options.ensureDatabase()
        Booty.Database.SetSetting(Booty.Database.RosterSettingKey("showOfflineMembers",page.nativeGuildTab), this:GetChecked() and true or false)
        options.clearSelection()
        options.refresh(true)
    end)
    RosterManagement.AttachModeToggle(page, page.modeButton, function()
        options.clearSelection()
        options.refresh(false)
    end)
    options.searchBox:SetScript("OnTextChanged", function() options.refresh(true) end)
    if not page.nativeGuildTab then Booty.UI.ComponentsAPI.AttachPlaceholder(options.searchBox,"Search...") end
    RosterManagement.SetListRefreshCallback(options.listController, options.refresh)

    page.layoutElapsed = 0; page.layoutWidth = 0; page.layoutHeight = 0
    page.tableViewport:SetScript("OnSizeChanged", function()
        if page:IsVisible() and (math.abs(this:GetHeight() - (page.measuredHeight or 0)) > 0.5 or math.abs(this:GetWidth() - (page.measuredWidth or 0)) > 0.5) then
            page.viewportChanged = true
            page:SetScript("OnUpdate", page.finishLayout)
        end
    end)
    local function QueueSectionLayout()
        if page:IsVisible() then
            page.viewportChanged = true
            page:SetScript("OnUpdate", page.finishLayout)
        end
    end
    page:SetScript("OnSizeChanged", QueueSectionLayout)
    page:SetScript("OnShow", QueueSectionLayout)
    page.tablePanel:SetScript("OnSizeChanged", QueueSectionLayout)
    page.actionsPanel:SetScript("OnSizeChanged", QueueSectionLayout)
    page.footer:SetScript("OnSizeChanged", QueueSectionLayout)
    page.finishLayout = function()
        this:SetScript("OnUpdate", nil)
        if not IsRosterVisible(this) then return end
        local currentWidth, currentHeight = this:GetWidth(), this:GetHeight()
        if RosterManagement.NeedsLayout(currentWidth, currentHeight, this.layoutWidth, this.layoutHeight, this.viewportChanged) then
            this.viewportChanged = nil
            this.layoutWidth = currentWidth; this.layoutHeight = currentHeight
            options.refresh(false)
        end
    end
    page:SetScript("OnHide", function()
        this:SetScript("OnUpdate", nil); this.fittedPanel:Hide()
        if this.dataController then RosterManagement.DeactivateDataController(this.dataController) end
        if this.memberMenu then this.memberMenu:Hide() end
        if this.memberReport then this.memberReport:Hide() end
        if this.noteEditor then this.noteEditor:Hide() end
        if this.ownsGuildControl and GuildControlPopupFrame then GuildControlPopupFrame:Hide();this.ownsGuildControl=nil end
    end)
end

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
    local CurrentData,Print=context.getData,context.printMessage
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
        startSharedScan=context.requestSharedScan,requestScan=context.requestScan,printMessage=Print,
        buildSnapshot=Guild.Services.Roster.BuildSnapshot,storeSnapshot=Guild.Services.Roster.StoreSnapshot,
        requestLiveScan=context.requestLiveScan,
        cancelLiveScan=function() return context.cancelLiveScan(view) end,
        refresh=Refresh,
    })
    renderer=Roster.CreateRenderer({page=page,scanButton=controls.scanButton,statusText=shell.status,summaryText=shell.lastScan,
        searchBox=shell.searchBox,visibleMembers=visibleMembers,selectedClasses=selectedClasses,selectedRanks=selectedRanks,
        sortMembers=function(a,b) return Roster.CompareMembers(a,b,sortKey,ascending) end,
        getLowestRankIndex=Guild.Services.Roster.GetLowestRankIndex,
        getMotd=function() return Guild.Services.GuildInformation.GetMessage("Guild Message of the Day") end,
    })
    requestAction=Roster.CreateGuildActionHandler({
        owner=page,
        getData=CurrentData,getSelectedName=function() return selectedName end,
        findMember=Guild.Services.Roster.FindMember,
        queueRefresh=context.queueRefresh,printMessage=Print,
    })
    Roster.AttachInteractions({page=page,exportButton=controls.exportButton,searchBox=shell.searchBox,listController=list,
        contentPanel=parent,ensureDatabase=Guild.Database.Ensure,requestScan=context.requestScan,
        clearSelection=function() selectedName=nil end,refresh=Refresh,
    })
    view=Roster.CreateLifecycle(page,page.dataController,Refresh)
    local show,hide=view.Show,view.Hide
    function view:Show()
        local available,message=context.isAvailable()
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
    function view:StopProgress() UI.ProgressBar.Stop(self.progress) end
    function view:OnScanStarted(startedAt)
        if self.frame:IsVisible() then UI.ProgressBar.Start(self.progress,"Scanning guild data",startedAt,7,94) end
    end
    function view:OnSharedScanStarted() Roster.SetRefreshPending(page.dataController,true) end
    function view:OnScanComplete()
        Roster.SetReady(page.dataController,true);Roster.SetRefreshPending(page.dataController,false);self:Refresh()
    end
    function view:OnScanFailed() Roster.SetRefreshPending(page.dataController,false);self:Refresh() end
    function view:OnRosterUpdate(pending) Roster.HandleGuildRosterUpdate(page.dataController,false,pending) end
    function view:HasLiveTracking()
        return self.frame:IsVisible() and page.dataController.liveTracking and Guild.Database.GetSetting("rosterLiveTrackingEnabled")
    end
    function view:OnSettingsChanged(key,active)
        if key=="rosterLiveTrackingEnabled" then
            if self.frame:IsVisible() and active then Roster.ActivateDataController(page.dataController,false)
            else Roster.DeactivateDataController(page.dataController) end
        end
        self:Refresh()
    end
    Roster.SetReady(page.dataController,CurrentData()~=nil)
    page:Hide()
    return view
end
