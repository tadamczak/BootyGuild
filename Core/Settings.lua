local Guild = BootyGuild
local fields = {}
local function Changed(key)
    if Guild.Controller then Guild.Controller.SettingsChanged(key) end
end
local function Field(key,label,kind,path,extra)
    local field = {key=key,label=label,type=kind,path=path,onChange=function() Changed(key) end}
    if extra then local name,value;for name,value in pairs(extra) do field[name]=value end end
    table.insert(fields,field)
end

local integratedUI = "Integrated UI"
local function NativeEnabled(db) return db.useBootyGuildTab == true end
Field("playerDetailsStyle","Player details style","choice",{"Addon UI","General"},
    {choices={{value="collapsible",label="Collapsible"},{value="window",label="Window"}}})
Field("rosterLiveTrackingEnabled","Live tracking","checkbox",{"Addon UI","General"},
    {tooltip="Refresh guild data while the Guild page is visible. Hidden pages do not track guild updates."})
Field("rosterHideSectionHeader","Hide section header","checkbox",{"Addon UI","Display"})
local display = {
    {"Class","Show class"},{"Level","Show lvl"},{"Zone","Show zone"},{"Rank","Show rank"},
    {"PublicNote","Show public note"},{"OfficerNote","Show officer note"},{"LastOnline","Show last online"},
    {"ClassFilter","Show class filter"},{"RankFilter","Show rank filter"},{"Search","Show search"},
    {"Offline","Show offline filter"},{"ColumnHeaders","Show column headers"},
}
for _, item in ipairs(display) do
    Field("rosterShow"..item[1],item[2],"checkbox",{"Addon UI","Display"},
        item[1]=="OfficerNote" and {enabled=function() return Guild.Services.Roster.CanManage("viewOfficerNote") end} or nil)
end
Field("rosterClassColors","Use class colors","checkbox",{"Addon UI","Member tile color"})
Field("rosterBackgroundColor","Background color","color",{"Addon UI","Member tile color"})
Field("rosterTextColor","Text color","color",{"Addon UI","Member tile color"})
Field("rosterHoverColor","Hover color","color",{"Addon UI","Member tile color"})
Field("rosterOddLightness","Odd record lightness (%)","slider",{"Addon UI","Member tile color"},{min=0,max=100,step=1})
-- This preference already belongs to the visible Guild filter bar. Keep it in
-- named profile snapshots without duplicating that checkbox in Settings.
Field("showOfflineMembers","Show offline members","checkbox",{"Addon UI","General"},{profileOnly=true,default=true})

Field("useBootyGuildTab","Use BootyGuild as default Guild tab","checkbox",{integratedUI,"General"},
    {default=false,tooltip="Show the BootyGuild roster inside the game's Guild tab. Disable to restore the native Guild view."})
Field("useBootyGuildLogo","Use Booty logo","checkbox",{integratedUI,"General"},{default=false,enabled=NativeEnabled})
local function NativeField(key,label,kind,section,extra)
    extra=extra or {};extra.enabled=extra.enabled or NativeEnabled
    extra.default=Guild.Database.Defaults[Guild.Database.NativeRosterKeys[key]]
    Field(Guild.Database.NativeRosterKeys[key],label,kind,{integratedUI,section},extra)
end
NativeField("playerDetailsStyle","Player details style","choice","General",{choices={{value="window",label="Window"},{value="collapsible",label="Collapsible"}}})
for _,item in ipairs(display) do
    NativeField("rosterShow"..item[1],item[2],"checkbox","Display",item[1]=="OfficerNote" and
        {enabled=function(db) return NativeEnabled(db) and Guild.Services.Roster.CanManage("viewOfficerNote") end} or nil)
end
NativeField("rosterClassColors","Use class colors","checkbox","Member tile color")
NativeField("rosterBackgroundColor","Background color","color","Member tile color")
NativeField("rosterBackgroundOpacity","Background opacity (%)","slider","Member tile color",{min=0,max=100,step=1})
NativeField("rosterTextColor","Text color","color","Member tile color")
NativeField("rosterHoverColor","Highlight color","color","Member tile color")
NativeField("rosterOddLightness","Odd record lightness (%)","slider","Member tile color",{min=0,max=100,step=1})
NativeField("showOfflineMembers","Show offline members","checkbox","Display",{profileOnly=true})
NativeField("rosterSortKey","Sort column","choice","Display",{profileOnly=true})
NativeField("rosterSortAscending","Sort ascending","checkbox","Display",{profileOnly=true})
local groups={
    {path={integratedUI,"Display"},enabled=NativeEnabled},
    {path={integratedUI,"Member tile color"},enabled=NativeEnabled},
}
function Guild.GetSettings() return {db=Guild.Database.Ensure(),fields=fields,groups=groups} end
