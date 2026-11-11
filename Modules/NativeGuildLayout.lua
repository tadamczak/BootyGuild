local Guild=BootyGuild
local UI=Guild.UI.Components
local Layout={}
Guild.Modules.NativeGuildLayout=Layout
local buttonArtwork={normal="Interface\\Buttons\\UI-Panel-Button-Up",pushed="Interface\\Buttons\\UI-Panel-Button-Down",
    disabled="Interface\\Buttons\\UI-Panel-Button-Disabled",highlight="Interface\\Buttons\\UI-Panel-Button-Highlight",coords={0,0.625,0,0.6875}}
local headerArtwork={path="Interface\\FriendsFrame\\WhoFrame-ColumnTabs",width=62,height=24,inset=5,coords={0,0.96875,0,0.75}}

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
    page.modeButton:SetWidth(32);page.modeButton:SetHeight(32)
    page.modeButton:ClearAllPoints();page.modeButton:SetPoint("BOTTOMRIGHT",page.tablePanel,"BOTTOMRIGHT",0,0)
    page.modeButton.label:ClearAllPoints();page.modeButton.label:SetPoint("RIGHT",page.modeButton,"LEFT",0,0)
    local available=math.max(1,width-44-page.modeButton.label:GetStringWidth())
    summary:ClearAllPoints();summary:SetPoint("BOTTOMLEFT",page.tablePanel,"BOTTOMLEFT",6,8)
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
    label:ClearAllPoints();label:SetPoint("TOPLEFT",page.footer,"TOPLEFT",6,-4);label:SetWidth(math.max(1,width-12));label:SetHeight(11)
    label:SetText(GUILD_MOTD_LABEL or "Guild Message Of The Day:")
    text:ClearAllPoints();text:SetPoint("TOPLEFT",label,"BOTTOMLEFT",0,-3);text:SetWidth(math.max(1,width-12));text:SetHeight(45)
    text:SetJustifyV("TOP");text:SetText(motd or "")
    local canEdit=Guild.Services.Roster.CanManage("motd")
    page.footer:EnableMouse(canEdit)
    if canEdit then text:SetTextColor(1,1,1) else text:SetTextColor(.65,.65,.65) end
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
    local topWidth=math.max(1,width-55)
    local showSearch,showOffline=settings.rosterShowSearch~=false,settings.rosterShowOffline~=false
    local offline=controls.showOffline
    local offlineWidth=showOffline and math.min(topWidth,174) or 0
    local searchWidth=math.max(1,topWidth-offlineWidth-4)
    if showSearch then
        controls.searchBox:Show();controls.searchBox:ClearAllPoints();controls.searchBox:SetPoint("TOPLEFT",owner,"TOPLEFT",71,-38)
        controls.searchBox:SetWidth(searchWidth);controls.searchBox:SetHeight(20)
    else controls.searchBox:Hide() end
    Layout.Font(offline.label);offline.label:SetText(SHOW_OFFLINE_MEMBERS or "Show Offline Members")
    if showOffline then
        offline:Show();offline.label:Show();offline:ClearAllPoints();offline:SetPoint("TOPRIGHT",owner,"TOPRIGHT",-47,-38)
        offline:SetWidth(20);offline:SetHeight(20)
        offline.label:ClearAllPoints();offline.label:SetPoint("RIGHT",offline,"LEFT",-5,1)
        offline.label:SetWidth(math.max(1,offlineWidth-25));offline.label:SetHeight(20)
    else offline:Hide();offline.label:Hide() end
    controls.filtersLabel:Hide();controls.searchLabel:Hide()
    if page.filterController and ((settings.rosterShowClassFilter==false and page.filterController.classPanel:IsVisible())
        or (settings.rosterShowRankFilter==false and page.filterController.rankPanel:IsVisible())) then page.filterController:Hide() end
    Layout.Summary(page,controls.status)
    return headerY
end

function Layout.Columns(columns,available)
    local total=0
    for _,column in ipairs(columns) do
        local weight=column.key=="name" and 83 or column.key=="zone" and 119 or column.key=="level" and 32 or column.key=="class" and 92 or 90
        column.nativeWeight=weight;total=total+weight
    end
    local used=0
    for index,column in ipairs(columns) do
        column.width=index==table.getn(columns) and math.max(1,available-used) or math.floor(available*column.nativeWeight/total)
        column.leftInset=column.key=="name" and 7 or 2;column.rightInset=2;column.gapAfter=0
        used=used+column.width
    end
end
function Layout.Row(row,settings)
    UI.SetAlternatingRowColor(row,settings.rosterBackgroundColor,row.visibleIndex,settings.rosterOddLightness)
    UI.SetRowColor(row,row.memberBackground,(settings.rosterBackgroundOpacity or 0)/100)
    local tint=settings.rosterHoverColor
    row.hover:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight");row.selection:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    row.hover:SetBlendMode("ADD");row.selection:SetBlendMode("ADD")
    row.hover:SetVertexColor(tint[1],tint[2],tint[3]);row.selection:SetVertexColor(tint[1],tint[2],tint[3])
end
