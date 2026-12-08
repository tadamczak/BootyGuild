local Booty = BootyGuild

Booty.Services.Roster = Booty.Services.Roster or {}
local RosterService = Booty.Services.Roster

function RosterService.IsInGuild()
    if type(IsInGuild) == "function" then
        local value = IsInGuild()
        return value ~= nil and value ~= false and value ~= 0
    end
    if type(GetGuildInfo) == "function" then
        local name = GetGuildInfo("player")
        return type(name) == "string" and name ~= ""
    end
    return false
end

local function SortText(a, b)
    return string.lower(a) < string.lower(b)
end

local Directory = BootyLib.GuildDirectory
local function CopyMember(member)
    -- Directory buffers are reusable; SavedVariables own independent records.
    return {
        name=member.name,level=member.level,class=member.class,rank=member.rank,rankIndex=member.rankIndex,
        publicNote=member.publicNote,officerNote=member.officerNote,online=member.online,
        zone=member.zone,status=member.status,
        lastOnlineYears=member.lastOnlineYears or 0,lastOnlineMonths=member.lastOnlineMonths or 0,
        lastOnlineDays=member.lastOnlineDays or 0,lastOnlineHours=member.lastOnlineHours or 0,
    }
end

local function SnapshotData(members, guildName, realmName, scanStartedAt)
    local scanTimestamp = time()
    local scanDuration = 0
    if scanStartedAt then scanDuration = GetTime() - scanStartedAt end
    return {
        guildName = guildName, realmName = realmName, addonVersion = Booty.version,
        scannedAt = scanTimestamp, scannedAtText = date("%Y-%m-%d %H:%M:%S", scanTimestamp),
        scanDurationSeconds = scanDuration, updatedAt = scanTimestamp, updatedBy = UnitName("player"),
        members = members,
    }
end

function RosterService.BuildSnapshot(scanStartedAt)
    Directory.Invalidate()
    local generation = Directory.GetGeneration()
    local job, failure = RosterService.StartSnapshot(scanStartedAt,generation)
    if not job then return nil,failure end
    while job.state == "working" do
        local state, reason = RosterService.StepSnapshot(job,nil,generation)
        if state == "failed" then return nil,reason end
    end
    return RosterService.FinishSnapshot(job,generation)
end

-- Deterministic engineering limits, not measured millisecond budgets. API
-- capture and cached-key merge placements have separate per-step caps.
RosterService.SNAPSHOT_WORK_LIMIT = 32
RosterService.SNAPSHOT_MERGE_WORK_LIMIT = 256

function RosterService.StartSnapshot(scanStartedAt, generation)
    -- Caller-owned generation tracks roster-cache events. Identity/count are
    -- additional guards, not a native transaction/revision guarantee.
    Booty.Diagnostics.Count("scans")
    Booty.Database.Ensure()
    local key, guildName, realmName = Booty.Database.GetGuildIdentity()
    if not key then return nil, "not-in-guild" end
    local total = Directory.GetMemberCount()
    if not total or total ~= total or total < 1 or total >= 1e300 then return nil, "not-ready" end
    return {
        state = "working", phase = "directory", generation = generation,
        directoryGeneration = Directory.GetGeneration(),
        guildKey = key, guildName = guildName, realmName = realmName,
        total = total, startedAt = scanStartedAt, captureIndex = 1,
        members = {}, scratch = {}, scratchFilled = 0, sortNames = {}, seenNames = {},
    }
end

function RosterService.CancelSnapshot(job, reason)
    if not job or job.state == "finished" then return end
    job.state, job.error = "failed", reason or "cancelled"
    job.members, job.scratch, job.sortNames, job.seenNames, job.directorySnapshot = nil, nil, nil, nil, nil
end

local function SnapshotContext(job, generation)
    if not job then return false, "not-ready" end
    if job.state == "failed" or job.state == "finished" then return false, job.error or job.state end
    if job.generation ~= generation or job.directoryGeneration ~= Directory.GetGeneration() then return false, "generation-changed" end
    local key = Booty.Database.GetGuildIdentity()
    if key ~= job.guildKey then return false, "guild-changed" end
    if Directory.GetMemberCount() ~= job.total then return false, "roster-changed" end
    return true
end

local function BeginMerge(job)
    job.mergeStart = 1
    job.leftIndex = 1
    job.leftEnd = math.min(job.total, job.mergeWidth)
    job.rightIndex = job.leftEnd + 1
    job.rightEnd = math.min(job.total, job.mergeWidth * 2)
    job.outputIndex = 1
end

local function MergePlacement(job)
    local left, right = job.leftIndex, job.rightIndex
    local takeLeft = right > job.rightEnd or (left <= job.leftEnd
        and job.sortNames[job.members[left]] <= job.sortNames[job.members[right]])
    local member
    if takeLeft then
        member = job.members[left]
        job.leftIndex = left + 1
    else
        member = job.members[right]
        job.rightIndex = right + 1
    end
    -- Initial fill uses insert so Lua5.0's stored sequence length advances.
    -- Later merge passes overwrite the already full buffer in place.
    if job.outputIndex > job.scratchFilled then
        table.insert(job.scratch, member)
        job.scratchFilled = job.outputIndex
    else
        job.scratch[job.outputIndex] = member
    end
    job.outputIndex = job.outputIndex + 1
    if job.outputIndex > job.rightEnd then
        job.mergeStart = job.mergeStart + job.mergeWidth * 2
        if job.mergeStart > job.total then
            job.members, job.scratch = job.scratch, job.members
            job.scratchFilled = job.total
            job.mergeWidth = job.mergeWidth * 2
            if job.mergeWidth >= job.total then job.state = "ready"; return end
            BeginMerge(job)
        else
            job.leftIndex = job.mergeStart
            job.leftEnd = math.min(job.total, job.mergeStart + job.mergeWidth - 1)
            job.rightIndex = job.leftEnd + 1
            job.rightEnd = math.min(job.total, job.mergeStart + job.mergeWidth * 2 - 1)
        end
    end
end

function RosterService.StepSnapshot(job, workLimit, generation)
    local valid, failure = SnapshotContext(job, generation)
    if not valid then
        RosterService.CancelSnapshot(job, failure)
        return "failed", failure, 0
    end
    if job.state == "ready" then return "ready", nil, 0 end
    if job.phase == "directory" then
        local snapshot = Directory.GetSnapshot()
        local used = 0
        if not snapshot then
            local capture, reason = Directory.Begin()
            if not capture then RosterService.CancelSnapshot(job,reason);return "failed",reason,0 end
            local limit = type(workLimit)=="table" and workLimit.capture or workLimit
            local status, result, work = Directory.Step(limit)
            used = work
            if status == "working" then return "working",nil,used end
            if status ~= "ready" then
                reason = result or status
                RosterService.CancelSnapshot(job,reason);return "failed",reason,used
            end
            snapshot = result
        end
        if table.getn(snapshot.members) ~= job.total then
            RosterService.CancelSnapshot(job,"roster-changed");return "failed","roster-changed",0
        end
        job.directorySnapshot,job.phase = snapshot,"capture"
        -- Keep directory reads and durable copying in separate bounded steps.
        return "working",nil,used
    end
    local captureLimit, mergeLimit
    if type(workLimit) == "table" then captureLimit, mergeLimit = workLimit.capture, workLimit.merge
    else captureLimit, mergeLimit = workLimit, workLimit end
    captureLimit = math.min(RosterService.SNAPSHOT_WORK_LIMIT,
        math.max(1, math.floor(tonumber(captureLimit) or RosterService.SNAPSHOT_WORK_LIMIT)))
    mergeLimit = math.min(RosterService.SNAPSHOT_MERGE_WORK_LIMIT,
        math.max(1, math.floor(tonumber(mergeLimit) or RosterService.SNAPSHOT_MERGE_WORK_LIMIT)))
    local units, captured, merged = 0, 0, 0
    while job.state == "working" do
        if job.phase == "capture" then
            if captured >= captureLimit then break end
            local source = job.directorySnapshot.members[job.captureIndex]
            local member = source and CopyMember(source)
            units = units + 1
            captured = captured + 1
            if not member then
                RosterService.CancelSnapshot(job, "not-ready")
                return "failed", "not-ready", units
            end
            local normalizedName = string.lower(member.name)
            if job.seenNames[normalizedName] then
                RosterService.CancelSnapshot(job, "roster-changed")
                return "failed", "roster-changed", units
            end
            job.seenNames[normalizedName] = true
            job.sortNames[member] = normalizedName
            table.insert(job.members, member)
            job.captureIndex = job.captureIndex + 1
            if job.captureIndex > job.total then
                job.seenNames = nil
                if job.total == 1 then job.state = "ready"
                else job.phase, job.mergeWidth = "sort", 1; BeginMerge(job) end
            end
        else
            if merged >= mergeLimit then break end
            MergePlacement(job)
            units = units + 1
            merged = merged + 1
        end
    end
    return job.state, nil, units
end

function RosterService.FinishSnapshot(job, generation)
    local valid, failure = SnapshotContext(job, generation)
    if not valid then RosterService.CancelSnapshot(job, failure); return nil, failure end
    if job.state ~= "ready" then return nil, "not-ready" end
    local snapshot = SnapshotData(job.members, job.guildName, job.realmName, job.startedAt)
    job.state = "finished"
    job.members, job.scratch, job.sortNames, job.seenNames = nil, nil, nil, nil
    return snapshot
end

function RosterService.StoreSnapshot(snapshot)
    Booty.Database.StoreRosterSnapshot(snapshot)
end

function RosterService.GetUniqueMemberValues(data, field)
    local values = {}
    local found = {}
    if data and data.members then
        local memberIndex
        for memberIndex = 1, table.getn(data.members) do
            local value = tostring(data.members[memberIndex][field] or "Unknown")
            if value == "" then value = "Unknown" end
            if not found[value] then
                found[value] = true
                table.insert(values, value)
            end
        end
    end
    table.sort(values, SortText)
    return values
end

function RosterService.FindMember(data, name)
    if not name or not data or not data.members then return nil end
    local memberIndex
    for memberIndex = 1, table.getn(data.members) do
        if data.members[memberIndex].name == name then return data.members[memberIndex] end
    end
    return nil
end

function RosterService.FindRankName(data, rankIndex)
    if not data or not data.members then return nil end
    local memberIndex
    for memberIndex = 1, table.getn(data.members) do
        if data.members[memberIndex].rankIndex == rankIndex then return data.members[memberIndex].rank end
    end
    return nil
end

function RosterService.GetLowestRankIndex(data)
    local lowest = 0
    if data and data.members then
        local memberIndex
        for memberIndex = 1, table.getn(data.members) do
            local rankIndex = tonumber(data.members[memberIndex].rankIndex) or 0
            if rankIndex > lowest then lowest = rankIndex end
        end
    end
    return lowest
end
