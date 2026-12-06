local Guild = BootyGuild
local NativeGuildTab = {}
local portraitTexture = "Interface\\AddOns\\BootyLib\\Textures\\MinimapIcon"
Guild.Modules.NativeGuildTab = NativeGuildTab

-- Match the visible FriendsFrame body, excluding its transparent artwork and tabs.
function NativeGuildTab.GetContentRect(owner)
    local width, height = Guild.UI.ComponentsAPI.GetFrameSpan(owner)
    return math.max(1, width - 57), math.max(1, height - 150), 16, 70, 41, 80
end

function NativeGuildTab.Create(options)
    local UI = Guild.UI.ComponentsAPI
    local controller = {}
    local panel, view, wrapper, previous, binding, selected
    local portrait, portraitOwner, savedTexture, savedCoords, appliedCoords, portraitOwned
    local logoButton

    local function SyncLogoButton()
        if not options.openSettings or not portraitOwned or portrait:GetTexture()~=portraitTexture then
            if logoButton then logoButton:Hide() end
            return
        end
        if not logoButton then
            logoButton=UI.CreateControl("BootyGuildNativeLogo",panel)
            logoButton:SetAllPoints(portrait)
            logoButton:SetScript("OnClick",function()
                if logoButton:IsVisible() and options.isEnabled() and BootyGuildDB.useBootyGuildLogo==true
                    and portraitOwned and portrait:GetTexture()==portraitTexture then options.openSettings() end
            end)
            UI.AttachTooltip(logoButton,"BootyGuild Settings","Click to open settings.")
        end
        logoButton:Show()
    end

    local function RestorePortrait()
        if logoButton then logoButton:Hide() end
        if not portraitOwned then return end
        local owned = portrait and portrait:GetTexture() == portraitTexture
        if owned and appliedCoords then
            local current = { portrait:GetTexCoord() }
            for index = 1, table.getn(appliedCoords) do
                if current[index] ~= appliedCoords[index] then owned = false; break end
            end
        end
        if owned then
            UI.SetTextureSource(portrait, savedTexture)
            if savedCoords then UI.SetTextureCoordinates(portrait, unpack(savedCoords)) end
        end
        savedTexture, savedCoords, appliedCoords, portraitOwned = nil, nil, nil, nil
    end
    local function ApplyPortrait()
        if BootyGuildDB.useBootyGuildLogo ~= true then RestorePortrait(); return end
        if portraitOwned then SyncLogoButton();return end
        if portraitOwner ~= FriendsFrame then portrait, portraitOwner = nil, FriendsFrame end
        if not portrait and FriendsFrame.GetRegions then
            -- The stock portrait is an unnamed 60x60 background texture. Find
            -- that existing region; never replace decorative frame artwork.
            local regions = { FriendsFrame:GetRegions() }
            for index = 1, table.getn(regions) do
                local region = regions[index]
                local texture = region.GetTexture and region:GetTexture()
                if type(texture) == "string" and string.lower(string.gsub(texture, "/", "\\")) == "interface\\friendsframe\\friendsframescrollicon" then
                    portrait = region; break
                end
            end
        end
        if not portrait then return end
        savedTexture = portrait:GetTexture()
        if portrait.GetTexCoord and portrait.SetTexCoord then
            savedCoords = { portrait:GetTexCoord() }
            UI.SetTextureCoordinates(portrait, 0, 1, 0, 1)
            appliedCoords = { portrait:GetTexCoord() }
        end
        UI.SetTextureSource(portrait, portraitTexture)
        portraitOwned = true
        SyncLogoButton()
    end

    local function Enabled() return options.isEnabled() == true end
    local function Selected() return selected or FriendsFrame and FriendsFrame.selectedTab == 3 end
    local function Hide()
        if panel then panel:Hide() end
        if view then view:Hide() end
        RestorePortrait()
    end
    local function Layout()
        local width, height, left, top, right, bottom = NativeGuildTab.GetContentRect(FriendsFrame)
        panel:ClearAllPoints()
        panel:SetPoint("TOPLEFT", FriendsFrame, "TOPLEFT", left, -top)
        panel:SetPoint("BOTTOMRIGHT", FriendsFrame, "BOTTOMRIGHT", -right, bottom)
        panel:SetWidth(width); panel:SetHeight(height)
    end
    local function Show()
        if not panel then
            panel = UI.CreateContainer("BootyGuildNativeGuildTab", FriendsFrame)
            panel:Hide()
            panel:SetFrameLevel(FriendsFrame:GetFrameLevel() + 3)
            Layout()
        end
        if not view then
            view = options.createView(panel)
            panel:SetScript("OnShow", function() ApplyPortrait(); Layout(); view:Show() end)
            panel:SetScript("OnHide", function() view:Hide(); RestorePortrait() end)
            panel:SetScript("OnSizeChanged", function()
                if panel:IsVisible() then view:OnResize() end
            end)
        end
        if panel:IsVisible() then ApplyPortrait(); Layout(); view:Refresh() else panel:Show() end
    end
    function controller:Sync()
        if not Enabled() then
            local restore = binding and Selected() and FriendsFrame and FriendsFrame:IsVisible()
            if binding then binding.active = false end
            Hide(); selected = false
            if wrapper and FriendsFrame_ShowSubFrame == wrapper then FriendsFrame_ShowSubFrame = previous end
            wrapper, previous, binding = nil, nil, nil
            if restore and type(FriendsFrame_ShowSubFrame) == "function" then FriendsFrame_ShowSubFrame("GuildFrame") end
            return true
        end
        if not FriendsFrame or not GuildFrame or type(FriendsFrame_ShowSubFrame) ~= "function" then
            Hide(); return false
        end
        if not wrapper then
            previous = FriendsFrame_ShowSubFrame
            local original = previous
            binding = {active=true}
            local current = binding
            wrapper = function(frameName)
                if current.active and Enabled() and frameName == "GuildFrame" then
                    original("BootyGuildGuildReplacement")
                    selected = true; Show()
                else
                    selected = false; Hide(); original(frameName)
                end
            end
            FriendsFrame_ShowSubFrame = wrapper
        end
        if FriendsFrame:IsVisible() and Selected() then FriendsFrame_ShowSubFrame("GuildFrame") end
        return true
    end
    function controller:IsVisible() return panel and panel:IsVisible() or false end
    return controller
end
