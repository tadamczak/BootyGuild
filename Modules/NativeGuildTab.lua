local Guild = BootyGuild
local NativeGuildTab = {}
Guild.Modules.NativeGuildTab = NativeGuildTab

-- Match the visible FriendsFrame body, excluding its transparent artwork and tabs.
function NativeGuildTab.GetContentRect(owner)
    local width, height = Guild.UI.Components.GetFrameSpan(owner)
    return math.max(1, width - 57), math.max(1, height - 136), 16, 56, 41, 80
end

function NativeGuildTab.Create(options)
    local UI = Guild.UI.Components
    local controller = {}
    local panel, view, wrapper, previous, binding, selected
    local function Enabled() return options.isEnabled() == true end
    local function Selected() return selected or FriendsFrame and FriendsFrame.selectedTab == 3 end
    local function Hide()
        if panel then panel:Hide() end
        if view then view:Hide() end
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
            panel:SetScript("OnShow", function() Layout(); view:Show() end)
            panel:SetScript("OnHide", function() view:Hide() end)
            panel:SetScript("OnSizeChanged", function()
                if panel:IsVisible() then view:OnResize() end
            end)
        end
        if panel:IsVisible() then Layout(); view:Refresh() else panel:Show() end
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
