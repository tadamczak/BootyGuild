local Guild = BootyGuild
local UI = Guild.UI.ComponentsAPI
local Statistics = Guild.Modules.GuildStatistics
local Factory = {}
Guild.Features = Guild.Features or {}
Guild.Features.StatisticsController = Factory

local Booty, GuildStatistics = Guild, Statistics
local IsPresentationVisible = Statistics.IsVisible
local HideResults, RenderTable = Statistics.HideResults, Statistics.RenderTable
local RefreshPresentation

local function ClearMap(values)
    local key
    for key in pairs(values) do values[key] = nil end
end
function GuildStatistics.ToggleEntry(controller, entry)
    if not IsPresentationVisible(controller) then return end
    if entry.kind == "group" then
        controller.expandedGroups[entry.value] = not controller.expandedGroups[entry.value]
    elseif entry.kind == "rawHeader" then
        controller.expandedRawSections[entry.rawKey] = not controller.expandedRawSections[entry.rawKey]
    else return end
    controller.projectionDirty = true
    RefreshPresentation(controller, false)
end

local Service = Booty.Services.GuildStatistics
-- Keep the legacy view fields available to callers, but pass only data to
-- calculations. The projection aliases existing buffers instead of copying rows.
local modelFields = {"model", "selectedRanks", "selectedClasses", "knownRanks", "knownClasses",
    "expandedGroups", "expandedRawSections", "rawRanks", "rawRankOrder", "rawClasses", "rawLevels",
    "rawRankMembers", "rawClassMembers", "rawLevelMembers", "sortKey", "sortAscending", "groupBy",
    "rawMode", "modelDirty", "projectionDirty"}
local function ModelState(controller)
    local state = controller.modelState
    if not state then state = {table={}}; controller.modelState = state end
    for _, key in ipairs(modelFields) do state[key] = controller[key] end
    state.table.memberScratch = controller.table.memberScratch
    state.table.entries = controller.table.entries
    return state
end
local function ApplyModelState(controller, state)
    controller.modelDirty, controller.projectionDirty = state.modelDirty, state.projectionDirty
end
local function ClearDerivedModel(controller)
    local state = ModelState(controller)
    Service.ClearDerivedModel(state)
    ApplyModelState(controller, state)
end
local function ProjectEntries(controller)
    local state = ModelState(controller)
    Service.ProjectEntries(state)
    ApplyModelState(controller, state)
end
local function BuildModel(controller,data)
    local state = ModelState(controller)
    Service.BuildModel(state,data,controller.search:GetText(),controller.level:GetText(),
        controller.rankGroup.panel.selectionTouched,controller.classGroup.panel.selectionTouched)
    ApplyModelState(controller, state)
    UI.FilterPanel.Refresh(controller.rankGroup.panel, controller.model.ranks, controller.selectedRanks, controller.filterChanged, true)
    UI.FilterPanel.Refresh(controller.classGroup.panel, controller.model.classes, controller.selectedClasses, controller.filterChanged, true)
end

if Booty.Diagnostics.Wrap then BuildModel=Booty.Diagnostics.Wrap("Guild Statistics model",BuildModel,2) end

local function OnStatisticsScan() this.statisticsController.startScan("statistics") end
local function SetControlText(control,text) if control.label then control.label:SetText(text) else control:SetText(text) end end
local function SetGroupByEnabled(view,enabled)
    if enabled then view.groupButton:Enable();view.groupButton.label:SetTextColor(1,1,1);UI.SetTextureTint(view.groupButton.arrow, 1,1,1)
    else view.groupPanel:Hide();view.groupButton:Disable();view.groupButton.label:SetTextColor(0.45,0.45,0.45);UI.SetTextureTint(view.groupButton.arrow, 0.45,0.45,0.45) end
    if UI.SetClassicButtonDisabled then UI.SetClassicButtonDisabled(view.groupButton,not enabled) end
end

function GuildStatistics.CreateController(options)
    local view=options.view
    options.page=view.page;options.view=view;options.rankGroup=view.rankGroup;options.classGroup=view.classGroup;options.level=view.level;options.search=view.search;options.table=view.table
    options.ready=false;options.groupBy="none";options.selectedRanks={};options.selectedClasses={};options.knownRanks={};options.knownClasses={};options.expandedGroups={};options.expandedRawSections={rank=false,class=false,level=false};options.sortKey="name";options.sortAscending=true;options.rawMode=false
    options.model={ranks={},classes={},rankSeen={},classSeen={},wrapperPool={},fullEntries={},groupHeaders={},rawRows={rank={},class={},level={}},rawPools={rank={},class={},level={}},rawHeaders={{},{},{}}}
    options.rawRanks={};options.rawRankOrder={};options.rawClasses={};options.rawLevels={0,0,0};options.rawRankMembers={};options.rawClassMembers={};options.rawLevelMembers={}
    options.modelDirty=true;options.projectionDirty=true
    view.groupBy="none";options.filterChanged=function() ClearMap(options.expandedGroups);GuildStatistics.Refresh(options) end;view.onFilterChanged=options.filterChanged
    options.table.scroll.refreshCallback=function() RefreshPresentation(options,false) end
    options.table.controller=options;options.table.onSort=function(key)
        if options.rawMode then return end
        if options.sortKey==key then options.sortAscending=not options.sortAscending else options.sortKey=key;options.sortAscending=true end
        GuildStatistics.Refresh(options)
    end
    view.rawButton.statisticsController=options;view.rawButton:SetScript("OnClick",function()
        local controller=this.statisticsController;controller.rawMode=not controller.rawMode;SetControlText(this,controller.rawMode and "Table Data" or "Raw Data");SetGroupByEnabled(controller.view,not controller.rawMode);GuildStatistics.Refresh(controller)
    end)
    options.page.statisticsController=options;view.host.statisticsController=options;view.scanButton.statisticsController=options;view.refreshButton.statisticsController=options
    view.scanButton:SetScript("OnClick",OnStatisticsScan);view.refreshButton:SetScript("OnClick",OnStatisticsScan)
    return options
end

function GuildStatistics.SetReady(controller,ready) controller.ready=ready and true or false;controller.modelDirty=true end
function GuildStatistics.IsReady(controller) return controller.ready end

function GuildStatistics.BeginScan(controller)
    controller.ready=false;controller.modelDirty=true
    if not IsPresentationVisible(controller) then return end
    HideResults(controller);controller.view.refreshButton:Hide();controller.view.scanButton:Hide();controller.view.empty:Hide()
end
function GuildStatistics.HandleScanFailure(controller)
    if not IsPresentationVisible(controller) then return end
    controller.view.scanButton:Show()
end

RefreshPresentation=function(controller,relayout)
    if not IsPresentationVisible(controller) then return end
    if controller.refreshing then return end
    controller.refreshing=true;Booty.Diagnostics.Count("uiRefreshes")
    if not controller.ready then
        if relayout then HideResults(controller);GuildStatistics.Layout(controller) end
        controller.refreshing=false;return
    end
    if controller.modelDirty then
        local data,guildName=controller.getData();guildName=guildName or "Guild";controller.view.guildTitle:SetText(guildName)
        controller.model.hasData=data and type(data.members)=="table" and true or false
        if not controller.model.hasData then
            controller.modelDirty=false;ClearDerivedModel(controller)
            HideResults(controller);controller.view.empty:SetText(guildName.." has no saved roster. Scan Guild Statistics to begin.");controller.view.empty:Show();controller.view.scanButton:Show()
        else
            controller.groupBy=controller.view.groupBy or "none"
            BuildModel(controller,data)
            controller.view.showing:SetText(tostring(controller.model.count));controller.view.showingLabel:Show();controller.view.showing:Show()
            controller.view.lastScan:SetText("Last scan: "..(data.scannedAtText or "Unknown"))
            controller.view.empty:Hide();controller.view.scanButton:Hide();controller.view.refreshButton:Show();controller.view.rawButton:Show();controller.view.actionPanel:Show();controller.view.filterPanel:Show()
        end
        relayout=true
    end
    if relayout then GuildStatistics.Layout(controller) end
    if not controller.model.hasData then controller.refreshing=false;return end
    if controller.projectionDirty then ProjectEntries(controller) end
    RenderTable(controller)
    local index
    for index=1,table.getn(controller.table.headers) do if controller.rawMode then controller.table.headers[index]:Hide() else controller.table.headers[index]:Show() end end
    controller.refreshing=false
end

-- External roster mutations explicitly invalidate the derived model, even
-- while hidden. Scroll, resize and accordion projection reuse its rows.
function GuildStatistics.Refresh(controller)
    controller.modelDirty=true;controller.projectionDirty=true
    RefreshPresentation(controller,true)
end

function GuildStatistics.CreateLifecycle(controller)
    return {
        Hide=function() controller.view.rankGroup.panel:Hide();controller.view.classGroup.panel:Hide();controller.view.groupPanel:Hide();controller.page:Hide();controller.view.host:Hide();UI.SetScrollBarVisible(getglobal("BootyGuildGuildStatisticsScrollScrollBar"),false) end,
        Show=function() controller.view.host:Show();controller.page:Show();GuildStatistics.Refresh(controller) end,
        Refresh=function() GuildStatistics.Refresh(controller) end,
        OnResize=function() RefreshPresentation(controller,true) end,
    }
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

function Factory.Create(parent,host,context)
    local CurrentData,Print=context.getData,context.printMessage
    local owner=NewPage(parent,host)
    local controller
    local function Refresh() if controller then Statistics.Refresh(controller) end end
    local content=Statistics.CreateView(owner,UI.StyleButton,Refresh)
    controller=Statistics.CreateController({page=owner,view=content,getData=CurrentData,startScan=context.requestSharedScan})
    local export=UI.CreateButton(content.page,nil,"Export Guild",100,26)
    Statistics.AttachExport(content,export)
    export:SetScript("OnClick",function() context.requestScan("reload") end)
    local view=Statistics.CreateLifecycle(controller)
    local show,hide=view.Show,view.Hide
    function view:Show()
        local available,message=context.isAvailable()
        if not available then Print(message);return false end
        show(self);return true
    end
    function view:Hide() hide(self);UI.ProgressBar.Stop(self.progress) end
    view.frame,view.page,view.controller,view.progress=owner,content.page,controller,Progress(content.page)
    function view:StopProgress() UI.ProgressBar.Stop(self.progress) end
    function view:OnScanStarted(startedAt)
        if self.frame:IsVisible() then UI.ProgressBar.Start(self.progress,"Scanning guild data",startedAt,7,94) end
    end
    function view:OnSharedScanStarted() Statistics.BeginScan(controller) end
    function view:OnScanComplete() Statistics.SetReady(controller,true);self:Refresh() end
    function view:OnScanFailed() Statistics.HandleScanFailure(controller) end
    Statistics.SetReady(controller,CurrentData()~=nil)
    owner:Hide()
    return view
end
