-- N-104: an ordinary scan cannot fill the recorder with routine label sizes.
-- Run the real scan, packing and restore paths with synthetic measurements.
local path = "addon/UDLBlackLedgerTest/"
local pending
function time() return 1800000000 end
function IsInInstance() return false, "none" end
function InCombatLockdown() return false end
function GetBuildInfo() return "test", "100", "test", 16001 end
function GetLocale() return "enUS" end
function GetScreenWidth() return 1920 end
function GetScreenHeight() return 1080 end
UIParent = {GetEffectiveScale=function() return 1 end}
C_Timer = {After=function(_, fn) assert(not pending); pending=fn end}
local function helper()
    local H = {rows={{238}}, groups={[238]="C"}, media={}, bindings={}, apiNames={}}
    assert(loadfile(path.."Results.lua"))("Test", H)
    assert(loadfile(path.."Inspect.lua"))("Test", H)
    H.probes = function() return function() end end
    H.readDiagnostics = function() return 0 end
    H.scanChecks = function() end
    return H
end
local H = helper()
H.code = "T2"
local raw, seen, warnings = 0, {}, {}
H.read = function(op, i, size)
    if op=="profile" then return 1, 60 end
    if op=="settings" then return 13, 1, 0, 0 end
    if op=="trackers" then return "10,12" end
    if op=="count" then return 71 end
    if op=="screen" then
        seen[size] = (seen[size] or 0) + 1
        local labels = {}
        for j=1,64 do labels[j] = (50+j).."."..size..".160" end
        local details = {}
        -- Include a warning at the end of each size, beyond the old capture cutoff.
        if i==1 or i==71 then
            local count = i==71 and size==13 and 12 or 1
            for n=1,count do
                local id = 65-n
                labels[id] = "129."..size..".115"
                details[n] = {1,id,129,115,size,size}
            end
            warnings[i.."/"..size] = count
        end
        local data = table.concat(labels,",")
        raw = raw + #data
        return "screen"..i, 0, #details, data, {details=details}
    end
end
assert(H.add(1,"E1,1:S3"))
H.inspect(true,function() end)
local ticks = 0
while pending do
    local f = pending
    pending = nil
    ticks = ticks + 1
    assert(ticks < 1000)
    f()
end
local s = assert(H.scanSummary())
assert(not H.running and s.interrupted==0 and s.tested==355 and s.attempts==355)
for _, size in ipairs({9,12,13,15,22}) do assert(seen[size]==71) end
assert(raw > H.captureLimit and H.captureLimit<=80000)
assert(s.warned==10 and s.totalWarnings==21 and H.verdict(238)==2)
local capture = assert(H.samples[1])
assert(s.limit==0 and not capture.full, "ordinary scan reported collection limit reached")
assert(capture.bytes<=H.captureLimit*.75, "no room left for gameplay")
assert(H.add(1,"E1,2:S4"))
local loaded = helper()
loaded.restore(assert(H.export()))
assert(loaded.scanSummary().limit==0 and not loaded.samples[1].full)
local events = loaded.contents(loaded.samples[1])
assert(events:find("E1,1:S3",1,true) and events:find("E1,2:S4",1,true))
local retained, attempts = 0, 0
for k,line in pairs(loaded.notes) do
    if k>=1101 and k<=1571 then
        local i,size,count = line:match("^(%d+),(%d+),0,(%d+),")
        assert(i and seen[tonumber(size)] and tonumber(i)>=1 and tonumber(i)<=71)
        attempts = attempts + 1
        if count~="0" then
            assert(warnings[i.."/"..size]==tonumber(count))
            for n=1,tonumber(count) do
                local detail = ",1,"..(65-n)..",129,115,"..size..","..size
                assert(line:find(detail,1,true), "lost warning dimensions for control "..(65-n))
                retained = retained + 1
            end
            warnings[i.."/"..size] = nil
        end
    end
end
assert(attempts==355 and retained==21 and not next(warnings))
print("71 screens at five sizes",raw,"raw bytes",capture.bytes,"recorded, all warnings retained")
