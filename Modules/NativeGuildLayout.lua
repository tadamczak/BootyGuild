local Guild=BootyGuild
local UI=Guild.UI.ComponentsAPI
local Layout={}
Guild.Modules.NativeGuildLayout=Layout
local buttonArtwork={normal="Interface\\Buttons\\UI-Panel-Button-Up",pushed="Interface\\Buttons\\UI-Panel-Button-Down",
    disabled="Interface\\Buttons\\UI-Panel-Button-Disabled",highlight="Interface\\Buttons\\UI-Panel-Button-Highlight",coords={0,0.625,0,0.6875}}
local headerArtwork={path="Interface\\FriendsFrame\\WhoFrame-ColumnTabs",width=62,height=24,inset=5,coords={0,0.96875,0,0.75}}
local offlineArtwork={path="Interface\\ClassTrainerFrame\\UI-ClassTrainer-FilterBorder",width=128,height=28,inset=12,coords={0,1,0,1}}

function Layout.Font(label)
    if GameFontNormalSmall and GameFontNormalSmall.GetFont then
        local path,size,flags=GameFontNormalSmall:GetFont()
        local oldPath,oldSize,oldFlags=label:GetFont()
        if path~=oldPath or size~=oldSize or flags~=oldFlags then label:SetFont(path,size,flags) end
    end
end
function Layout.Header(button)
    UI.SetAtlasSurface(button,headerArtwork);button:SetHeight(24)
    Layout.Font(button.label);button.label:SetTextColor(1,1,1)
    button.label:ClearAllPoints();button.label:SetPoint("LEFT",button,"LEFT",8,0);button.label:SetPoint("RIGHT",button,"RIGHT",-2,0)
end
function Layout.Summary(page,summary)
    local width=UI.GetFrameSpan(page:GetParent())
    Layout.Font(summary);Layout.Font(page.modeButton.label)
    summary:SetTextColor(1,.82,0)
    page.modeButton:SetWidth(32);page.modeButton:SetHeight(32)
    page.modeButton:ClearAllPoints();page.modeButton:SetPoint("BOTTOMRIGHT",page.tablePanel,"BOTTOMRIGHT",-4,1)
    page.modeButton.label:ClearAllPoints();page.modeButton.label:SetPoint("RIGHT",page.modeButton,"LEFT",0,0)
    local available=math.max(1,width-44-page.modeButton.label:GetStringWidth())
    summary:ClearAllPoints();summary:SetPoint("BOTTOMLEFT",page.tablePanel,"BOTTOMLEFT",7,9)
    summary:SetWidth(available);summary:SetHeight(16);summary:SetJustifyV("MIDDLE")
end
function Layout.Chrome(page,controls,motd)
    local settings=page.rosterSettings
    local width,height=UI.GetFrameSpan(page:GetParent())
    page.sectionTitle:Hide();controls.footer.rule:Hide()
    UI.SetSurfaceTransparent(page.tablePanel,true);UI.SetSurfaceTransparent(page.actionsPanel,true)
    UI.SetSurfaceTransparent(page.footer,true);UI.SetSurfaceTransparent(page.filterToolbar,true)
    -- FriendsFrame.xml: headers y70, MOTD y344, actions end at y430.
    local footerHeight,actionsHeight=66,26
    page.actionsPanel:SetHeight(actionsHeight)
    page.actionsPanel:ClearAllPoints();page.actionsPanel:SetPoint("BOTTOMLEFT",page,"BOTTOMLEFT",0,0)
    page.actionsPanel:SetPoint("BOTTOMRIGHT",page,"BOTTOMRIGHT",0,0)
    page.footer:ClearAllPoints();page.footer:SetPoint("BOTTOMLEFT",page.actionsPanel,"TOPLEFT",0,0)
    page.footer:SetPoint("BOTTOMRIGHT",page.actionsPanel,"TOPRIGHT",0,0);page.footer:SetHeight(footerHeight)
    page.tablePanel:ClearAllPoints();page.tablePanel:SetPoint("TOPLEFT",page,"TOPLEFT",0,0)
    page.tablePanel:SetPoint("BOTTOMRIGHT",page.footer,"TOPRIGHT",0,0)
    page.tablePanelHeight=math.max(0,height-footerHeight-actionsHeight)
    local label,text=page.footer.guild,page.footer.motd
    Layout.Font(label);Layout.Font(text)
    label:ClearAllPoints();label:SetPoint("TOPLEFT",page.footer,"TOPLEFT",7,-4);label:SetWidth(math.max(1,width-14));label:SetHeight(11);label:SetJustifyH("LEFT")
    label:SetText(GUILD_MOTD_LABEL or "Guild Message Of The Day:")
    text:ClearAllPoints();text:SetPoint("TOPLEFT",label,"BOTTOMLEFT",0,-3);text:SetWidth(math.max(1,width-12));text:SetHeight(45)
    text:SetJustifyV("TOP");text:SetText(motd or "")
    local canEdit=Guild.Services.Roster.CanManage("motd")
    page.footer:EnableMouse(canEdit)
    text:SetTextColor(1,1,1)
    controls.refreshButton:Hide()
    local available=math.max(3,width-4)
    local x=0
    for index,action in ipairs(controls.actions) do
        local button=action.button
        local span=index==1 and math.floor(available*123/325) or index==2 and math.floor(available*98/325) or width-x
        button:ClearAllPoints();button:SetPoint("BOTTOMLEFT",page.actionsPanel,"BOTTOMLEFT",x,2)
        button:SetWidth(span);button:SetHeight(22);button:SetScale(1);button:Show()
        UI.SetButtonArtwork(button,buttonArtwork);Layout.Font(button.label)
        UI.FitButtonLabel(button,math.max(1,span-8))
        UI.SetButtonEnabled(button,not action.permission or Guild.Services.Roster.CanManage(action.permission))
        x=x+span+2
    end
    -- The stock top row starts next to the portrait; optional filters occupy
    -- an additional row inside the body instead of widening the native window.
    local toolbar=page.filterToolbar
    toolbar:ClearAllPoints();toolbar:SetPoint("TOPLEFT",page,"TOPLEFT",0,0);toolbar:SetPoint("TOPRIGHT",page,"TOPRIGHT",0,0)
    local flow=page.nativeFilterFlow or {};page.nativeFilterFlow=flow
    for index=table.getn(flow),1,-1 do table.remove(flow,index) end
    for _,entry in ipairs(page.nativeFilters) do
        local button=entry.control
        if settings[entry.key]~=false then button:Show();button.bootyFlowWidth=math.min(width,math.max(84,button.label:GetStringWidth()+30));table.insert(flow,button)
        else button:Hide() end
    end
    local headerY=0
    if table.getn(flow)>0 then toolbar:Show();local used=UI.LayoutFlow(toolbar,flow,6,2,math.max(1,width-12),6);toolbar:SetHeight(used+4);headerY=-used-4
    else toolbar:Hide() end
    local owner=page:GetParent():GetParent()
    local topWidth=math.max(1,width-63)
    local showSearch,showOffline=settings.rosterShowSearch~=false,settings.rosterShowOffline~=false
    local offline=controls.showOffline
    local offlineWidth=showOffline and math.min(topWidth,174) or 0
    local searchWidth=math.max(1,topWidth-offlineWidth)
    if showSearch then
        controls.searchBox:Show();controls.searchBox:ClearAllPoints();controls.searchBox:SetPoint("TOPLEFT",owner,"TOPLEFT",79,-38.5)
        controls.searchBox:SetWidth(searchWidth);controls.searchBox:SetHeight(20)
    else controls.searchBox:Hide() end
    Layout.Font(offline.label);offline.label:SetText(SHOW_OFFLINE_MEMBERS or "Show Offline Members")
    if not page.nativeOfflineSurface then
        page.nativeOfflineSurface=UI.CreateContainer(nil,page.tablePanel)
        page.nativeOfflineSurface:SetFrameLevel(page.tablePanel:GetFrameLevel())
        page.nativeOfflineSurface:EnableMouse(false);UI.SetAtlasSurface(page.nativeOfflineSurface,offlineArtwork)
        page.nativeOfflineSurface:SetPoint("TOPRIGHT",owner,"TOPRIGHT",-42,-38)
        page.nativeOfflineSurface:SetWidth(174);page.nativeOfflineSurface:SetHeight(28)
    end
    if showOffline then
        page.nativeOfflineSurface:Show()
        offline:Show();offline.label:Show();offline:ClearAllPoints();offline:SetPoint("TOPRIGHT",owner,"TOPRIGHT",-50,-39.5)
        offline:SetWidth(20);offline:SetHeight(20)
        offline.label:ClearAllPoints();offline.label:SetPoint("RIGHT",offline,"LEFT",-5,1)
        offline.label:SetWidth(0);offline.label:SetHeight(20);offline.label:SetJustifyH("RIGHT")
    else offline:Hide();offline.label:Hide();page.nativeOfflineSurface:Hide() end
    controls.filtersLabel:Hide();controls.searchLabel:Hide()
    if page.filterController and ((settings.rosterShowClassFilter==false and page.filterController.classPanel:IsVisible())
        or (settings.rosterShowRankFilter==false and page.filterController.rankPanel:IsVisible())) then page.filterController:Hide() end
    Layout.Summary(page,controls.status)
    return headerY
end

local columnWidths={name=81,zone=118,level=30,class=92,rank=73,notes=88,officer=88,lastOnline=75}
local columnInsets={name=13,zone=13,level=9,class=11,rank=12,notes=5,officer=5,lastOnline=12}
function Layout.Columns(columns,available,statusMode)
    -- Native header spans include the two-unit overlaps. Flexible text columns
    -- absorb the gutter or space released by hidden columns, keeping cell insets.
    available=math.max(1,available-(statusMode and 10 or 6))
    local total,flexible,count=0,0,0
    for _,column in ipairs(columns) do
        column.nativeWeight=columnWidths[column.key]
        column.nativeFlexible=column.key=="zone" or column.key=="notes" or column.key=="officer"
        total=total+column.nativeWeight
        if column.nativeFlexible then flexible=flexible+column.nativeWeight;count=count+1 end
    end
    local delta,used=available-total,0
    local proportional=delta<0 and (count==0 or flexible+delta<count*40)
    for index,column in ipairs(columns) do
        local width=column.nativeWeight
        if proportional then width=width*available/total
        elseif column.nativeFlexible then width=width+delta*width/flexible
        elseif count==0 and index==1 then width=width+delta end
        column.width=index==table.getn(columns) and math.max(1,available-used) or math.max(1,math.floor(width))
        column.leftInset=columnInsets[column.key];column.rightInset=2;column.gapAfter=0;column.topInset=-3
        used=used+column.width
    end
    for index,column in ipairs(columns) do
        local nextColumn=columns[index+1]
        column.cellWidth=math.max(1,column.width-column.leftInset+(nextColumn and nextColumn.leftInset-5 or -2))
        if column.key=="level" then column.cellWidth=math.min(20,column.cellWidth) end
    end
end
function Layout.Row(row,settings)
    UI.SetAlternatingRowColor(row,settings.rosterBackgroundColor,row.visibleIndex,settings.rosterOddLightness)
    UI.SetRowColor(row,row.memberBackground,(settings.rosterBackgroundOpacity or 0)/100)
    local tint=settings.rosterHoverColor
    local width=math.max(1,math.min(298,row:GetWidth()-4))
    if row.nativeHighlightWidth~=width then
        row.nativeHighlightWidth=width
        row.hover:ClearAllPoints();row.hover:SetPoint("TOPLEFT",row,"TOPLEFT",4,-2);row.hover:SetWidth(width);row.hover:SetHeight(16)
        row.selection:ClearAllPoints();row.selection:SetPoint("TOPLEFT",row,"TOPLEFT",4,-2);row.selection:SetWidth(width);row.selection:SetHeight(16)
    end
    UI.SetTextureSource(row.hover, "Interface\\FriendsFrame\\UI-FriendsFrame-HighlightBar");UI.SetTextureSource(row.selection, "Interface\\FriendsFrame\\UI-FriendsFrame-HighlightBar")
    row.hover:SetBlendMode("ADD");row.selection:SetBlendMode("ADD")
    UI.SetTextureTint(row.hover, tint[1],tint[2],tint[3]);UI.SetTextureTint(row.selection, tint[1],tint[2],tint[3])
end
