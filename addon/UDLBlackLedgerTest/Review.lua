-- My results is a view over the evidence. Opening it never takes another
-- reading, starts a test, or turns an unfinished check into a question.
local _, H = ...
local titles = {
    [17]="Quest proof", [27]="Profile and War Room keys", [94]="A quest from an item",
    [95]="Questie group quests", [110]="Proof and Phylactery keys", [127]="Streamer mode key",
    [136]="Welcome after time away", [141]="Tracker positions", [189]="Small window",
    [237]="Window size", [243]="Moving the loot rule", [508]="Moving the camping card",
    [523]="Quick bounty key", [557]="Hold the pull key", [562]="Wanted item",
    [579]="Chart the world", [581]="New map pieces", [583]="Campfire buffs",
    [815]="Roster actions", [890]="Pinned screen key", [920]="Souls on logout",
    [921]="Souls after a night at the inn", [925]="Your own map pin", [945]="Gear comparison",
    [1047]="After the fight", [1048]="Enemy portrait", [1049]="Send a bounty payment",
    [351]="Kill on Sight after a death", [358]="Giant's Bane", [647]="World buff items",
    [649]="Fishing contest", [650]="Mining contest", [721]="Rare kill",
    [1432]="Recovery time limit", [429]="Rising together", [538]="Two bounties in one mail",
    [666]="Layer warning", [943]="Contest winner", [435]="Dungeon boss names",
    [441]="Empty Flasks alert", [448]="Quest turn-in", [449]="Instance and group readings",
    [456]="Sacrifice after the final boss", [460]="Group delivery", [667]="Soft Reserve roll",
    [668]="Loot Council vote", [669]="Returning to a raid", [670]="Flasks for a boss",
    [671]="Boss jobs", [672]="Last pull warning", [675]="Boss names and locations",
    [676]="Boss briefing", [678]="Boss pulls", [683]="Wanted loot alert",
    [685]="Stay to the end", [686]="Fill-in request", [954]="Resuming a run",
    [955]="Late joiners", [1003]="Proof after a run", [1151]="Rite Record",
    [1174]="Run recap", [1445]="Guild run confirmation", [1451]="Boss times",
    [706]="Phylactery payout", [736]="Match goal", [1398]="Eligible teammates",
    [482]="High Order leader", [98]="Dungeon keys", [99]="Readiness and repair",
    [168]="Screen fit", [169]="Tab spacing", [179]="Memory, screens and timers",
    [236]="Text sizes", [238]="Screen scan", [496]="Window opening time",
    [561]="Worth going back", [567]="Tradable armor", [720]="Alliance towns",
    [900]="Settings retained", [980]="Notice draft", [1088]="Quiz choices",
    [1136]="Evidence code", [1196]="Calendar realm time", [1197]="Quest journal dates",
    [1227]="Plan my Path navigation", [1228]="Campaign name and run date",
    [1229]="Calendar pickers", [1230]="Looking for group requests", [1231]="Roster controls",
    [1301]="Most Wanted buttons", [1303]="Tracker count", [1313]="Accented letters",
    [1352]="Floating list height", [1387]="Long welcome", [1390]="Listing progress",
    [1405]="Interested at large text", [1413]="Last heard on Calendar",
    [1420]="Tracker spacing", [1427]="Run names", [1132]="Member record on reload",
}
local function title(id)
    return titles[id] or H.titles and H.titles[id] or H.lines and H.lines[id] or "Check "..id
end
local function numbers(text)
    local out = {}
    for n in (text or ""):gmatch("%-?%d+") do out[#out+1] = tonumber(n) end
    return out
end
local function clock(t)
    if not t or t<=0 then return "Time unknown" end
    if date then
        local ok,at = pcall(date,"%d %b %H:%M",t)
        if ok and at then return at end
    end
    return ("%02d:%02d UTC"):format(math.floor(t/3600)%24, math.floor(t/60)%60)
end
local function version(n)
    return ("%d.%d.%d"):format(math.floor(n/10000),math.floor(n/10)%1000,n%10)
end
-- An unobservable result stays outside the queue of human questions.
local limits={}
local function blocked(reason,...)
    for i=1,select("#",...) do limits[select(i,...)]=reason end
end
blocked("tooltip not verified",94,945)
blocked("waypoint not verified",95,448)
blocked("link click not verified",111)
blocked("welcome not observed",136,921)
blocked("layout history missing",141)
blocked("sightings incomplete",153)
blocked("chat delivery unknown",182)
blocked("motion not measured",189)
blocked("flag interval unclear",301)
blocked("plate may have vanished",303)
blocked("need both reports",338,441,666,668,686,882,943)
blocked("stake not matched",343)
blocked("kill not matched",351,721)
blocked("corpse range unclear",357)
blocked("no matched distance row",359)
blocked("need both countdowns",429)
blocked("boss list not verified",435,675,676)
blocked("timer source unclear",450)
blocked("target not verified",456,1048)
blocked("leader not verified",482)
blocked("card actions unknown",508,514)
blocked("pin not matched",513,925)
blocked("item identity unavailable",562)
blocked("map reveal not verified",579,581)
blocked("no expected buff list",583)
blocked("item not matched",647)
blocked("loot source uncertain",649,650)
blocked("need all group reports",667,670,671,685,1445,1451)
blocked("raid reset unverified",669)
blocked("pull timing uncertain",672)
blocked("cause not matched",674)
blocked("actions not linked",815)
blocked("run identity unverified",954)
blocked("prompt not observed",1047)
blocked("kill timing uncertain",1432)
blocked("timing needs live play",1483)
local function action(id)
    if limits[id] then return end
    local group=H.groups[id]
    if group=="A" then return "question" end
    if group=="C" then return "scan" end
    if id==419 or id==460 then return "group" end
    if H.activeRead and H.activeRead[id] then return "read" end
    if H.waitFor and H.waitFor[id] then return "record" end
end

local stages={"Overview","Readings","Single reading","Settings","Player access","Game calls",
    "Trackers","Keys","Media","Screen count","Screen","Scan checks"}
local why={"missing link","blocked","read error","empty","cannot parse","could not read"}
local waiting={
    [403]="waiting for the right conditions", [404]="could not read",
    [405]="incomplete scan", [406]="waiting for a prior reading",
}
local triggers={
    [215]="a whisper", [216]="an unguilded player", [302]="two enemies",
    [303]="ghost nameplates", [304]="enemy combat", [306]="an outdoor kill",
    [354]="a stronger enemy", [355]="a friendly stranger", [360]="a nearby guildmate",
    [419]="a combat group test", [434]="a locked hand", [460]="a group test",
    [463]="a raid lockout", [474]="a battleground kill", [478]="two scoreboards",
    [483]="a public quest link", [677]="a pull test",
    [300]="two guilded targets", [305]="new sightings", [341]="a pet kill",
    [346]="a close enemy", [358]="Giant's Bane", [449]="a ready check",
    [504]="a flight map", [515]="one bounty payment", [538]="two bounties by mail",
    [678]="the first boss pull", [683]="a Wanted gear alert", [920]="a canceled logout",
    [955]="a late guildmate", [1003]="saved run proof", [1049]="a bounty payment",
    [1151]="a Rite Record", [1174]="a run recap", [1398]="the Interested list",
    [1490]="Member Notes edits", [1502]="a shield drag and click",
}
local placeNeeds={"solo play","the open world","a guildmate","a dungeon","a raid","a battleground"}
local addonNeeds={[112]="Auctionator",[187]="BountyHunter",[349]="BountyHunter",[563]="AtlasLoot",[992]="Overlord"}
local YOUR_TURN, WAITING, WORKED, NOT_READY = 1, 2, 3, 4
local function status(id,verdict,choice)
    local group=H.groups[id]
    if verdict==1 then return group=="A" and "You confirmed it" or "Helper: worked", WORKED end
    if group=="B" and not action(id) then
        return "Not tested: "..(limits[id] or "no active observer"), NOT_READY
    end
    local issue=H.notes[60000+id]
    if issue then
        local m=numbers(issue)
        return (m[1]==3 and "Reading" or "List").." "..(why[m[2]] or "unreadable")..(m[2]==1 and ". Reload." or ". Retry scan.")
    end
    local reason
    if group=="A" and not H.eligible(id,choice) then
        local q=H.questions[id]
        local name=addonNeeds[id]
        if name and not _G[name] then return "Helper: waiting for "..(name=="BountyHunter" and "Bounty Hunter" or name) end
        return "Helper: waiting for "..(placeNeeds[q.place] or "a chance")
    end
    for _,s in pairs(H.steps[id] or {}) do
        if s.answer==3 then
            if s.judge==2 then return s.reason==7 and "Your turn: not sure" or "Your turn: later", YOUR_TURN end
            reason=waiting[s.reason] or reason
        end
    end
    if reason then return "Helper: "..reason end
    if group=="A" then
        local answered=H.steps[id] and H.steps[id][H.required[id]]
        if answered and answered.answer==1 then return "Helper: waiting for proof" end
        return "Your turn", YOUR_TURN
    end
    if group=="B" then return "Helper: waiting for "..(triggers[id] or H.waitFor and H.waitFor[id] or "a group test") end
    if id==238 and H.notes[7] then return "Helper: incomplete scan" end
    return "Helper: waiting for a scan"
end
local expected={
    [1]="The Ledger opens and shows the current version.",
    [2]="Potions in your bags are counted.", [92]="The quest log and items can be read.",
    [137]="All screen files load.", [215]="The whisper reaches the Ledger.",
    [302]="Both targets have a level reading.", [338]="The creature is identified.",
    [354]="The higher enemy's level is recorded.", [419]="A group reply arrives during combat.",
    [433]="The Ledger counts a boss kill once.", [460]="A reply arrives in and out of combat.",
    [474]="The Ledger records both sides of the killing blow.",
    [478]="Both scoreboard readings include the enemy names.",
    [483]="A public quest link is read.", [503]="The mailbox controls are available.",
    [577]="Professions and reputation can be read.",
    [580]="The world chart reports a valid count of zones with levels.",
    [706]="The stake returns with half again.", [736]="The completed goal pays three Souls.",
    [900]="Settings are unchanged after reload.",
}
local observation={
    [51]="Sample played", [52]="Diagnostic received", [53]="New alert",
    [54]="Loot line shown", [55]="Roll started", [56]="Could not read",
    [57]="Waiting for an opportunity", [58]="Playback refused",
}
local function observed(id,f)
    if f.judge==2 then
        local parts={}
        for i=1,f.total-1 do
            local s=H.steps[id] and H.steps[id][i]
            if s and s.attempt==f.attempt and s.answer==1 then
                parts[#parts+1]=observation[s.reason] or "Step "..i.." worked"
            end
        end
        return #parts>0 and table.concat(parts,". ") or "Needs personal judgment"
    end
    if H.groups[id]=="A" then return observation[f.reason] or "Step "..f.index.." failed" end
    local facts=H.results[id] and numbers(H.results[id][5])
    if facts and #facts>=6 and f.time==facts[2] then
        if id==706 then return ("Stake %d. Returned %d. Bonus %d. Gain %d."):format(unpack(facts,3,6)) end
        if id==736 then return ("Goals credited %d. Souls earned %d."):format(facts[5],facts[6]) end
        if id==580 then return ("Zones %d. With levels %d."):format(facts[3],facts[4]) end
        if id==503 or id==215 or id==433 or id==354 or id==483 or id==338 then
            return ("Readings before %d, after %d. Misses %d."):format(facts[4],facts[5],facts[6])
        end
    end
    if f.version~=H.version then return "Problem saved in "..version(f.version) end
    return "Step "..f.index.." gave a different result."
end
local function problem(row,f,verdict)
    local id=row[1]
    local q=H.questions[id]
    local target=expected[id] or q and q.expected
    if not target and row[4] and #row[4]<=66 then target=row[4] end
    local retry=action(id)
    local nextStep=({question="Try the step again in the same place.",scan="Scan again outside combat.",
        record="Start recording and repeat the activity.",read="Repeat the activity, then take a fresh reading.",
        group="Try the group test again with a guildmate."})[retry]
    local retested=f.version~=H.version or (H.attempts[id] or 1)>f.attempt or f.attempt>1
    return {
        id=id,title=title(id),action=retry,
        where=(H.places[f.place] or "Earlier report").."  "..clock(f.time),
        expected=target or title(id).." should work on step "..f.index..".",
        saw=observed(id,f),
        said=f.judge==2 and (q and q.reasons[f.reason] or "No") or "No answer needed",
        next=nextStep or "Keep this result for the guild owner.",
        workedAgain=retested and verdict==1,
        retest=retested and ("Latest test: "..({"worked","problem","not tested yet"})[verdict]) or "No later test",
    }
end

local failed={[-2]="Screen could not draw",[-3]="The screen changed",[-4]="No dimensions available",[-5]="Could not read"}
local flag={"Cut off text","Text too wide","Text too tall","White cover","Outside page","Below top","Repeated tip",
    "Could not read","Shortened on purpose","Nothing to scroll","Overlaps a button","Below the page","Beyond the right edge"}
local kinds={"Label","Button caption","Texture","Page","Card","Scroll bar","Tracker line","Control"}
local positions={[0]="place unknown","top left","top center","top right","middle left","center","middle right",
    "bottom left","bottom center","bottom right"}
local function location(code)
    -- Older readings stored an index with no stable meaning.
    local kind=kinds[math.floor((code-60000)/10)]
    if kind then return kind..", "..positions[code%10] end
end
local function screenName(m)
    local ok,key=pcall(H.read,"title",m[1])
    local name=ok and type(key)=="string" and (not issecretvalue or not issecretvalue(key)) and key or "Screen "..m[1]
    return name.."  size "..m[2]
end
local function detail(m)
    local info=failed[m[3]]
    if info then return info end
    for j=13,#m-5,6 do
        local i=m[j]
        if flag[i] and i~=9 and i~=8 then
            local s=flag[i]
            if i==3 then s=s..(" (%d high, room %d)"):format(m[j+4],m[j+5]) end
            if i==2 or i==5 then s=s..(" (%d wide, room %d)"):format(m[j+2],m[j+3]) end
            return s,location(m[j+1])
        end
    end
    for j=6,9 do if (m[j] or 0)>0 then return flag[j-2] end end
    return ("Fit warnings %d. Cut off labels %d."):format(m[3],m[4])
end
local function scanProblems(out,summary)
    local hidden,shortened={0,0,0,0},{}
    if not summary then return hidden,shortened end
    local step=H.steps[238] and H.steps[238][1]
    local place=step and H.places[step.place] or "Scan"
    local function add(name,goal,saw,tip,control)
        local where=place.."  "..clock(summary.startTime)
        out[#out+1]={id=238,action="scan",title=name,where=control and where.."    "..control or where,
            expected=goal,saw=saw,said="No answer needed",next=tip,retest="Latest scan"}
    end
    for n=1101,1599 do
        local v=H.notes[n]
        if v then
            local m=numbers(v)
            local fit=m[3]
            local name
            for j=13,#m-5,6 do
                if m[j]==9 then
                    name=name or screenName(m)
                    shortened[#shortened+1]={id=238,title=name,status=flag[9].."\n"..(location(m[j+1]) or "Place unknown")}
                end
            end
            if fit==-1 then
                if hidden[m[5]] then hidden[m[5]]=hidden[m[5]]+1 end
            elseif fit and (fit==-2 or fit==-3 or fit==-4 or fit>=0 and
                (fit>0 or (m[4] or 0)>0 or (m[6] or 0)+(m[7] or 0)+(m[8] or 0)+(m[9] or 0)>0)) then
                local saw,control=detail(m)
                add(name or screenName(m),fit<0 and "A complete reading of this screen." or
                    "Everything fits and stays readable.",saw,"Reopen the screen and run the scan again.",control)
            end
        end
    end
    for i,code in ipairs(numbers(H.notes[5])) do
        if code==0 then
            local file=H.media[i] or "Media "..i
            add(file:match("[^/\\]+$") or file,"The game accepts this file.",
                "The game did not load the file.","Restart the game fully and scan again.")
        end
    end
    return hidden,shortened
end
local interrupted={"combat","new zone","logout","canceled","lost access","read error","in progress"}
local function counts(s,hidden,shortened,done,bad,open)
    local n,full=0,H.notes[14]=="1" or s and s.limit==1
    for _,c in pairs(H.samples) do
        full=full or c.full
        -- Read packed records in place. Avoid unpacking the entire report.
        local function tally(text,start,stop)
            local pos=start or 1
            while pos and pos<=(stop or #text) do
                if text:find("^[EBX]%d+,",pos) then n=n+1 end
                local nextRow=text:find(";",pos,true)
                pos=nextRow and nextRow+1
            end
        end
        if c.backing then tally(c.backing,c.first,c.last) end
        for _,chunk in ipairs(c) do tally(chunk) end
    end
    local elapsed=(H.duration or 0)+(H.started and time()-H.started or 0)
    local list={
        ("Version %s    %s    %d seconds recorded"):format(version(H.version),H.recording and "Recording" or "Not recording",elapsed),
        ("Checks    Worked %d    Problem %d    Not tested yet %d"):format(done,bad,open),
        ("Captures %d    %s"):format(n,full and "Collection limit reached" or "Within collection limits"),
    }
    if s then
        list[#list+1]=("Scan %s    %d seconds    %s"):format(clock(s.startTime),s.elapsed,
            s.menu==1 and "Own order" or s.menu==0 and "A to Z" or "Order unknown")
        list[#list+1]=("Screen attempts %d    With warnings %d    Unavailable %d"):format(s.attempts,s.warned,s.unavailable)
        list[#list+1]=("Unavailable    Rank %d    Progress %d    Setting %d    Switch %d"):format(unpack(hidden))
        list[#list+1]=("Warnings %d    Failed measurements %d"):format(s.totalWarnings,s.measurementErrors)
        list[#list+1]=("Helper errors %d    Media failures %d    Media unread %d"):format(s.helperErrors,s.mediaFailed,s.mediaUnknown)
        list[#list+1]=s.interrupted==0 and "Scan completed" or "Scan incomplete: "..(interrupted[s.interrupted] or "try again")
        if shortened>0 then list[#list]=list[#list].."    Shortened on purpose "..shortened.." (Other checks)" end
    else
        list[#list+1]=H.notes[7] and "Previous version. Scan again for current details." or "No scan yet"
    end
    local function hint(stage,reason)
        local label=stages[stage] or "Reading"
        local retry=reason==1 and "Reload both addons." or "Retry out of combat."
        list[#list+1]=label.." "..(why[reason] or "unreadable")..". "..retry
    end
    if H.notes[60000] then hint(unpack(numbers(H.notes[60000]))) end
    local other=numbers(H.notes[15])
    for i=1,#other,2 do if #list<12 then hint(other[i],other[i+1]) end end
    return list
end

local function earlierScan(s)
    local prior=H.notes[16]
    if not prior or prior==H.notes[7] then return end
    local numbersThen=numbers(prior)
    if not numbersThen[15] then return end
    local latest="Not tested yet"
    if s and s.interrupted==0 then
        latest=("Latest: warnings %d, media failures %d, measurement errors %d"):format(s.totalWarnings,s.mediaFailed,s.measurementErrors)
    end
    return {id=238,title="Earlier scan",where=version(numbersThen[15]).."  "..clock(numbersThen[8]),
        expected="The screens fit and the media load.",
        saw=("Warnings %d. Media failures %d. Measurement errors %d."):format(numbersThen[6],numbersThen[4],numbersThen[5]),
        said="No answer needed",next="Run a fresh scan outside combat.",retest=latest,action="scan"}
end

function H.problemCount()
    local s=H.scanSummary()
    local n=s and s.warned+s.mediaFailed or 0
    if s and s.measurementErrors>0 then
        for i=1101,1599 do
            -- An unreadable value is open, never a problem.
            if H.notes[i] and H.notes[i]:find("^%d+,%d+,%-[234],") then n=n+1 end
        end
    end
    local old=earlierScan(s)
    local specific=n>0
    if old then n=n+1 end
    for id in pairs(H.failures) do
        if H.groups[id] and H.groups[id]<="C" and (id~=238 or not old and (not specific or H.verdict(id)~=2)) then n=n+1 end
    end
    return n
end
function H.review(choice)
    local s=H.scanSummary()
    local problems,rows={},{}
    local hidden,shortened=scanProblems(problems,s)
    local scans=#problems
    local old=earlierScan(s)
    if old then problems[#problems+1]=old end
    local totals={0,0,0}
    for _,row in ipairs(H.rows) do
        local id=row[1]
        if H.groups[id] and H.groups[id]<="C" then
            local v=H.verdict(id)
            totals[v]=totals[v]+1
            local f=H.failures[id]
            if f then
                if id~=238 or not old and (scans==0 or v~=2) then problems[#problems+1]=problem(row,f,v) end
            else
                local label,priority=status(id,v,choice)
                rows[#rows+1]={id=id,title=title(id),status=label,priority=priority or WAITING,done=v==1,action=action(id)}
            end
        end
    end
    table.sort(rows,function(a,b)
        if a.priority~=b.priority then return a.priority<b.priority end
        local left,right=a.title:lower(),b.title:lower()
        if left==right then return a.id<b.id end
        return left<right
    end)
    for _,r in ipairs(shortened) do rows[#rows+1]=r end
    return {problems=problems,rows=rows,counts=counts(s,hidden,#shortened,unpack(totals))}
end
