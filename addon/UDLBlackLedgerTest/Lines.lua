local _, H = ...
H.lines = {
    [1]="Version and interface",
    [2]="Bag counts",
    [92]="Quest log, quest items and Questie",
    [111]="Chat links",
    [112]="Auctionator",
    [113]="WeakAuras, AtlasLoot and data bar",
    [117]="War Camp",
    [121]="Battle replay",
    [123]="Myrkul speaks",
    [137]="Panel files",
    [144]="Look",
    [153]="Bounty claims",
    [182]="Undo and chat",
    [187]="Outside bounties",
    [199]="Elite quests",
    [208]="Weekly rank cap",
    [215]="Whisper",
    [216]="Unguilded group",
    [503]="Mailbox help",
    [504]="Zone warnings",
    [577]="Quests and unlocks",
    [580]="World chart",
    [1411]="War Camp skills",
    [882]="Guild",
    [300]="Enemy guild names",
    [301]="PvP flag",
    [302]="Enemy levels",
    [303]="Ghost nameplates",
    [304]="Combat start",
    [305]="Omen sightings",
    [306]="Open world kill",
    [338]="Rare calls",
    [339]="Nameplate marks",
    [341]="Pet kills",
    [343]="The last word",
    [346]="Enemy range and buffs",
    [350]="Armory links",
    [354]="High enemy level",
    [355]="Friendly stranger",
    [357]="Rise and strike together",
    [513]="Guild sightings",
    [514]="Camping card",
    [359]="Shared positions and group range",
    [360]="Group range",
    [361]="Same layer",
    [397]="Same layer sightings",
    [419]="Group message during combat",
    [515]="Mail confirmation",
    [433]="Boss kills",
    [434]="Whispers inside instances",
    [449]="Saved instances, durability and group positions",
    [450]="Pull timers",
    [460]="Group delivery in and out of combat",
    [463]="Raid lockout",
    [674]="Death recap",
    [677]="Pull delivery",
    [474]="Battleground kill",
    [478]="Scoreboard during and after",
    [705]="Phylactery",
    [483]="Public quest link",
}
-- The first value is the conclusion. 0 needs an attempt, 1 worked, 2 problem, 3 partial.
-- A read on demand follows the step shown on the card. Automatic reads do not attest to it.
local function verdict(i, v, requested)
    local a,b,c,d,e,f=unpack(v)
    local function test(ok) return ok and 1 or 2 end
    if i==577 then return test(a==1 and (b==1 or c==1)) end
    if i==580 then return test(a>0 and b>=0 and b<=a) end
    if i==705 and H.context()==4 then return test(a==1) end
    if not requested then return 3 end
    if i==2 then return test(a==1 and b>0) end
    if i==92 then return test(a==1 and b>0 and c==1 and d>0) end
    if i==123 then return a==0 and b==0 and 0 or test(a==1) end
    if i==137 and (a~=24 or b~=1) then return 2 end
    if i==503 then return test(a==1 or b==1 or c==1) end
    if i==504 then return a==0 and 0 or test(b>0) end
    if i==300 then return b<2 and 0 or test(a>=0 and a<=b) end
    if i==302 then return b<2 and 0 or test(a>0 and a<=b) end
    if i==303 or i==304 or i==360 then return test(a==1) end
    if i==305 then return test(a>0 and b>0) end
    if i==306 or i==474 then
        if i==474 and H.context()~=4 or i==306 and H.context()~=1 then return 0 end
        return test(a>0 and b>=0 and c>=0 and d>=0 and f>0)
    end
    if i==346 then return a==0 and 0 or test(b>0 or c==1) end
    if i==434 then return H.context()==2 and test(a>0 or b==1) or 0 end
    if i==449 then return H.context()==2 and test(a==1 and b==1 and c==1) or 0 end
    if i==199 or i==216 or i==355 or i==419 or i==463 or i==460 or i==677 then
        for j=1,#v,3 do
            if v[j]+v[j+1]==0 then return 0 end
            if v[j+1]>0 then return v[j]>0 and 3 or 2 end
            if i~=355 and i~=463 and v[j+2]<0 then return 0 end
        end
        return 1
    end
    return 3
end
local function read(wanted)
    local data=H.read("lines")
    if not data then return end
    for key,raw in data:gmatch("(%d+):([%d,%-]+)") do
        local i=tonumber(key)
        if H.lines[i] and (not wanted or i==wanted) then
            local values={}
            for x in raw:gmatch("%-?%d+") do values[#values+1]=tonumber(x) end
            local answer=verdict(i,values,wanted~=nil)
            if wanted or not H.notes[20000+i] or answer==1 or answer==2 then
                H.note(20000+i,answer,unpack(values))
            end
            if answer==1 or answer==2 then
                H.mark(i,1,answer,values[1],values[2],values[3],values[4])
            end
            if wanted then table.insert(values,1,answer); return values end
        end
    end
end
function H.readLine(id)
    if H.lines[id] then return read(id) end
end
function H.readLines() read() end
