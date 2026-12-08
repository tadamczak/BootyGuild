local Query = {}
BootyGuild.Services.RosterQuery = Query

function Query.MatchesFilters(member, selectedClasses, selectedRanks, showOffline)
    local className = tostring(member.class or "Unknown")
    local rankName = tostring(member.rank or "Unknown")
    if className == "" then className = "Unknown" end
    if rankName == "" then rankName = "Unknown" end
    if not showOffline and not member.online then return false end
    return (not selectedClasses or selectedClasses[className]) and (not selectedRanks or selectedRanks[rankName])
end

function Query.MatchesSearch(member, query)
    if query == "" then return true end
    local searchable = string.lower(
        tostring(member.name or "") .. " " .. tostring(member.level or "") .. " " ..
        tostring(member.class or "") .. " " .. tostring(member.rank or "") .. " " ..
        tostring(member.rankIndex or "") .. " " .. tostring(member.publicNote or "") .. " " ..
        tostring(member.officerNote or "") .. " " .. tostring(member.zone or "") .. " " ..
        tostring(member.status or "") .. " " .. tostring(member.online)
    )
    return string.find(searchable, query, 1, true) ~= nil
end

function Query.FilterMembers(target, data, query, selectedClasses, selectedRanks, showOffline)
    local targetIndex
    for targetIndex = table.getn(target), 1, -1 do table.remove(target, targetIndex) end
    if not data or not data.members then return target end
    local memberIndex
    for memberIndex = 1, table.getn(data.members) do
        local member = data.members[memberIndex]
        if Query.MatchesSearch(member, query)
            and Query.MatchesFilters(member, selectedClasses, selectedRanks, showOffline) then
            table.insert(target, member)
        end
    end
    return target
end

local lastOnlineParts = {"lastOnlineYears", "lastOnlineMonths", "lastOnlineDays", "lastOnlineHours"}

function Query.CompareMembers(a, b, sortKey, ascending)
    if not sortKey then return string.lower(tostring(a.name or "")) < string.lower(tostring(b.name or "")) end
    local aValue, bValue
    if sortKey == "level" then
        aValue, bValue = tonumber(a.level) or 0, tonumber(b.level) or 0
    elseif sortKey == "rank" then
        aValue, bValue = tonumber(a.rankIndex) or 999, tonumber(b.rankIndex) or 999
    elseif sortKey == "lastOnlineHours" then
        -- Keep the saved sort key, but compare all API duration components.
        aValue, bValue = a.online and 0 or 1, b.online and 0 or 1
        if aValue == bValue and not a.online then
            for _, key in ipairs(lastOnlineParts) do
                aValue, bValue = tonumber(a[key]) or 0, tonumber(b[key]) or 0
                if aValue ~= bValue then break end
            end
        end
    else
        aValue, bValue = string.lower(tostring(a[sortKey] or "")), string.lower(tostring(b[sortKey] or ""))
    end
    if aValue == bValue then aValue, bValue = string.lower(tostring(a.name or "")), string.lower(tostring(b.name or "")) end
    if ascending then return aValue < bValue end
    return aValue > bValue
end
