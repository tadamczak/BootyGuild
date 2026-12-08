local Guild = BootyGuild
local UI = Guild.UI.ComponentsAPI
local Statistics = Guild.Modules.GuildStatistics
local Factory = {}
Guild.Features = Guild.Features or {}
Guild.Features.StatisticsController = Factory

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
    local Controller,runtime,CurrentData,Print=context.controller,context.runtime,context.getData,context.printMessage
    local owner=NewPage(parent,host)
    local controller
    local function Refresh() if controller then Statistics.Refresh(controller) end end
    local content=Statistics.CreateView(owner,UI.StyleButton,Refresh)
    controller=Statistics.CreateController({page=owner,view=content,getData=CurrentData,startScan=Controller.RequestShared})
    local export=UI.CreateButton(content.page,nil,"Export Guild",100,26)
    Statistics.AttachExport(content,export)
    export:SetScript("OnClick",function() Controller.RequestScan("reload") end)
    local view=Statistics.CreateLifecycle(controller)
    local show,hide=view.Show,view.Hide
    function view:Show()
        local available,message=Controller.IsAvailable()
        if not available then Print(message);return false end
        show(self);return true
    end
    function view:Hide() hide(self);UI.ProgressBar.Stop(self.progress) end
    view.frame,view.page,view.controller,view.progress=owner,content.page,controller,Progress(content.page)
    runtime.views.statistics=view
    Statistics.SetReady(controller,CurrentData()~=nil)
    owner:Hide()
    return view
end
