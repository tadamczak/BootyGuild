local Booty = BootyGuild
local Service = {}
Booty.Services.GuildStatistics = Service

local function Lower(value) return string.lower(tostring(value or "")) end
local function SortNames(a,b) return Lower(a)<Lower(b) end
local function ClearMap(values)
    local key
    for key in pairs(values) do values[key] = nil end
end
local function AddUniqueMember(groups, groupName, memberName)
    local group=groups[groupName]
    if not group then group={};groups[groupName]=group end
    if group[memberName] then return 0 end
    group[memberName]=true
    return 1
end
local function DisplayRank(value)
    if value == nil or value == "" then return "Unknown" end
    return tostring(Booty.Services.RankPolicy.GetDisplayName(value))
end
local function DisplayClass(value) return value and value ~= "" and value or "Unknown" end
local function ClearArray(values)
    local index
    -- Lua 5.0 remembers lengths written by insert/remove. Every cleared
    -- sequence below is refilled with insert, so remove keeps that length valid.
    for index = table.getn(values), 1, -1 do table.remove(values,index) end
end

local function MemberGroupValue(member, groupBy)
    if groupBy == "class" then return DisplayClass(member.class) end
    if groupBy == "rank" then return DisplayRank(member.rank) end
    if groupBy == "level" then return tostring(tonumber(member.level) or 0) end
    return ""
end

local function SortMembers(a, b)
    local aGroup, bGroup = a.group or "", b.group or ""
    if aGroup ~= bGroup then
        if a.groupNumber and b.groupNumber then return a.groupNumber < b.groupNumber end
        return Lower(aGroup) < Lower(bGroup)
    end
    if a.sortNumber ~= b.sortNumber then return a.sortAscending and a.sortNumber < b.sortNumber or (not a.sortAscending and a.sortNumber > b.sortNumber) end
    if a.sortText ~= b.sortText then return a.sortAscending and a.sortText < b.sortText or (not a.sortAscending and a.sortText > b.sortText) end
    local aName,bName=a.sortName,b.sortName
    if aName==bName then return false end
    return a.sortAscending and aName<bName or (not a.sortAscending and aName>bName)
end

local function UpdateWrappedMember(wrapped,member,group,groupNumber,controller)
    local number,text=0,""
    if controller.sortKey=="level" then number=tonumber(member.level) or 0
    elseif controller.sortKey=="rank" then number=tonumber(member.rankIndex) or 999;text=Lower(DisplayRank(member.rank))
    elseif controller.sortKey=="class" then text=Lower(DisplayClass(member.class))
    else text=Lower(member.name) end
    wrapped.kind="member";wrapped.member=member;wrapped.group=group;wrapped.groupNumber=groupNumber
    wrapped.sortNumber=number;wrapped.sortText=text;wrapped.sortAscending=controller.sortAscending;wrapped.sortName=Lower(member.name)
    return wrapped
end

local function ClearWrappedMembers(pool, first)
    local index
    for index=first,table.getn(pool) do
        local wrapped=pool[index]
        wrapped.member=nil;wrapped.group=nil;wrapped.groupNumber=nil;wrapped.sortText=nil;wrapped.sortName=nil
    end
end

local function ResetUniqueGroups(groups)
    local _,members
    for _,members in pairs(groups) do ClearMap(members) end
end

local function DropUnusedGroups(groups, counts)
    local name
    for name in pairs(groups) do if not counts[name] or counts[name]==0 then groups[name]=nil end end
end

local function SortRawRanks(a,b)
    if a.index==b.index then return a.sortName<b.sortName end
    return a.index>b.index
end
local function SortRawClasses(a,b) return a.sortName<b.sortName end
local rawSectionKeys={"rank","class","level"}
local rawSectionTitles={"Members by Rank","Members by Class","Members by Level"}
local rawLevelLabels={"1 - 30lvl","31 - 59lvl","60lvl"}

local function UpdateRawRow(rows, pool, index, name, count, rankIndex, className)
    local row=pool[index]
    if not row then row={};pool[index]=row end
    row.kind=className and "rawClass" or "raw";row.label=name;row.count=count;row.index=rankIndex
    row.className=className;row.countText="- "..count.." members";row.sortName=Lower(name)
    table.insert(rows,row)
end

local function ReleaseRawRows(model)
    local sectionIndex,rowIndex
    for sectionIndex=1,3 do
        local key=rawSectionKeys[sectionIndex]
        ClearArray(model.rawRows[key])
        local pool=model.rawPools[key]
        for rowIndex=1,table.getn(pool) do
            pool[rowIndex].label=nil;pool[rowIndex].className=nil;pool[rowIndex].countText=nil;pool[rowIndex].sortName=nil
        end
    end
end

local function ClearDerivedModel(controller)
    local model=controller.model
    ClearArray(model.fullEntries);ClearArray(controller.table.memberScratch);ClearArray(controller.table.entries);ClearWrappedMembers(model.wrapperPool,1)
    ClearArray(model.ranks);ClearArray(model.classes);ClearMap(model.rankSeen);ClearMap(model.classSeen)
    ClearMap(controller.rawRanks);ClearMap(controller.rawRankOrder);ClearMap(controller.rawClasses)
    ClearMap(controller.rawRankMembers);ClearMap(controller.rawClassMembers);ClearMap(controller.rawLevelMembers)
    controller.rawLevels[1]=0;controller.rawLevels[2]=0;controller.rawLevels[3]=0
    ReleaseRawRows(model)
    local index
    for index=1,table.getn(model.groupHeaders) do model.groupHeaders[index].value=nil;model.groupHeaders[index].count=0 end
    model.count=0;model.builtRaw=false;controller.projectionDirty=false
end

local function BuildRawEntries(controller)
    local model=controller.model
    local rankRows,classRows,levelRows=model.rawRows.rank,model.rawRows.class,model.rawRows.level
    ClearArray(rankRows);ClearArray(classRows);ClearArray(levelRows)
    local name,count
    local index=0
    for name,count in pairs(controller.rawRanks) do
        index=index+1;UpdateRawRow(rankRows,model.rawPools.rank,index,name,count,controller.rawRankOrder[name] or 999)
    end
    table.sort(rankRows,SortRawRanks)
    index=0
    for name,count in pairs(controller.rawClasses) do
        index=index+1;UpdateRawRow(classRows,model.rawPools.class,index,name,count,nil,name)
    end
    table.sort(classRows,SortRawClasses)
    index=0
    local band
    for band=1,3 do
        if controller.rawLevels[band]>0 then
            index=index+1;UpdateRawRow(levelRows,model.rawPools.level,index,rawLevelLabels[band],controller.rawLevels[band])
        end
    end
    local sectionIndex,rowIndex
    for sectionIndex=1,3 do
        local key=rawSectionKeys[sectionIndex]
        local rows=model.rawRows[key]
        local header=model.rawHeaders[sectionIndex]
        header.kind="rawHeader";header.value=rawSectionTitles[sectionIndex];header.rawKey=key;header.count=0
        table.insert(model.fullEntries,header)
        for rowIndex=1,table.getn(rows) do
            local row=rows[rowIndex]
            row.rawIndex=rowIndex;row.rawKey=key;header.count=header.count+row.count
            table.insert(model.fullEntries,row)
        end
        local pool=model.rawPools[key]
        for rowIndex=table.getn(rows)+1,table.getn(pool) do
            pool[rowIndex].label=nil;pool[rowIndex].className=nil;pool[rowIndex].countText=nil;pool[rowIndex].sortName=nil
        end
    end
end

local function BuildTableEntries(controller)
    local model,scratch=controller.model,controller.table.memberScratch
    table.sort(scratch,SortMembers)
    local previousGroup,groupEntry,groupIndex=nil,nil,0
    local index
    for index=1,table.getn(scratch) do
        local wrapped=scratch[index]
        if controller.groupBy~="none" and wrapped.group~=previousGroup then
            groupIndex=groupIndex+1;groupEntry=model.groupHeaders[groupIndex]
            if not groupEntry then groupEntry={kind="group"};model.groupHeaders[groupIndex]=groupEntry end
            groupEntry.value=wrapped.group;groupEntry.count=0
            table.insert(model.fullEntries,groupEntry);previousGroup=wrapped.group
        end
        if groupEntry then groupEntry.count=groupEntry.count+1 end
        wrapped.child=controller.groupBy~="none";wrapped.rowIndex=groupEntry and groupEntry.count or index
        table.insert(model.fullEntries,wrapped)
    end
    for index=groupIndex+1,table.getn(model.groupHeaders) do model.groupHeaders[index].value=nil;model.groupHeaders[index].count=0 end
end

local function BuildModel(controller, data, query, level, rankTouched, classTouched)
    local model=controller.model
    ClearArray(controller.table.memberScratch);ClearArray(model.fullEntries)
    local ranks,classes,rankSeen,classSeen=model.ranks,model.classes,model.rankSeen,model.classSeen
    ClearArray(ranks);ClearArray(classes);ClearMap(rankSeen);ClearMap(classSeen)
    if controller.rawMode or model.builtRaw then
        ClearMap(controller.rawRanks);ClearMap(controller.rawRankOrder);ClearMap(controller.rawClasses)
        controller.rawLevels[1]=0;controller.rawLevels[2]=0;controller.rawLevels[3]=0
        ResetUniqueGroups(controller.rawRankMembers);ResetUniqueGroups(controller.rawClassMembers);ResetUniqueGroups(controller.rawLevelMembers)
    end
    local rankHasSelection,classHasSelection=false,false
    local selectedName
    for selectedName in pairs(controller.selectedRanks) do if controller.selectedRanks[selectedName] then rankHasSelection=true;break end end
    for selectedName in pairs(controller.selectedClasses) do if controller.selectedClasses[selectedName] then classHasSelection=true;break end end
    query = Lower(query)
    level = tonumber(level)
    local count,index=0,nil
    for index = 1, table.getn(data.members) do
        local member = data.members[index]
        local rank, className = DisplayRank(member.rank), DisplayClass(member.class)
        if not rankSeen[rank] then rankSeen[rank] = true; table.insert(ranks, rank) end
        if not classSeen[className] then classSeen[className] = true; table.insert(classes, className) end
        if controller.knownRanks[rank] == nil then controller.knownRanks[rank] = true; controller.selectedRanks[rank] = true end
        if controller.knownClasses[className] == nil then controller.knownClasses[className] = true; controller.selectedClasses[className] = true end
        local matchesQuery = query == "" or string.find(Lower(member.name), query, 1, true) or string.find(Lower(rank), query, 1, true) or string.find(Lower(className), query, 1, true)
        local rankMatches = not rankTouched or not rankHasSelection or controller.selectedRanks[rank]
        local classMatches = not classTouched or not classHasSelection or controller.selectedClasses[className]
        if rankMatches and classMatches and (not level or tonumber(member.level) == level) and matchesQuery then
            count=count+1
            if controller.rawMode then
                local memberKey=Lower(member.name)
                controller.rawRanks[rank]=(controller.rawRanks[rank] or 0)+AddUniqueMember(controller.rawRankMembers,rank,memberKey)
                controller.rawClasses[className]=(controller.rawClasses[className] or 0)+AddUniqueMember(controller.rawClassMembers,className,memberKey)
                controller.rawRankOrder[rank]=math.min(controller.rawRankOrder[rank] or 999,tonumber(member.rankIndex) or 999)
                local memberLevel=tonumber(member.level) or 0
                local levelBand=memberLevel<=30 and 1 or (memberLevel<60 and 2 or 3)
                controller.rawLevels[levelBand]=controller.rawLevels[levelBand]+AddUniqueMember(controller.rawLevelMembers,levelBand,memberKey)
            else
                local wrapped=model.wrapperPool[count]
                if not wrapped then wrapped={};model.wrapperPool[count]=wrapped end
                table.insert(controller.table.memberScratch,UpdateWrappedMember(wrapped,member,MemberGroupValue(member,controller.groupBy),controller.groupBy=="level" and tonumber(member.level) or nil,controller))
            end
        end
    end
    table.sort(ranks,SortNames);table.sort(classes,SortNames)
    ClearWrappedMembers(model.wrapperPool,controller.rawMode and 1 or count+1)
    DropUnusedGroups(controller.rawRankMembers,controller.rawRanks);DropUnusedGroups(controller.rawClassMembers,controller.rawClasses);DropUnusedGroups(controller.rawLevelMembers,controller.rawLevels)
    if controller.rawMode then
        BuildRawEntries(controller)
        for index=1,table.getn(model.groupHeaders) do model.groupHeaders[index].value=nil;model.groupHeaders[index].count=0 end
    else
        BuildTableEntries(controller)
        if model.builtRaw then ReleaseRawRows(model) end
    end
    model.builtRaw=controller.rawMode;model.count=count
    controller.modelDirty=false;controller.projectionDirty=true
end

local function ProjectEntries(controller)
    local entries,full=controller.table.entries,controller.model.fullEntries
    ClearArray(entries)
    local index
    for index=1,table.getn(full) do
        local entry=full[index]
        if entry.kind=="group" or entry.kind=="rawHeader"
            or (entry.kind=="member" and (not entry.child or controller.expandedGroups[entry.group]))
            or (entry.kind~="member" and controller.expandedRawSections[entry.rawKey]) then
            table.insert(entries,entry)
        end
    end
    controller.projectionDirty=false
end

Service.BuildModel = BuildModel
Service.ClearDerivedModel = ClearDerivedModel
Service.ProjectEntries = ProjectEntries
