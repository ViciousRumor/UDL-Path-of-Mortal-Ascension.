-- Test the optional window against the same synthetic game and font metrics as fit.lua.
-- An optional capture callback lets the offline renderer draw these exact states.
local capture=...
if type(capture)~="function" then capture=nil end
local file=assert(io.open("tests/addon/draw.lua"))
local draw=file:read("*a"); file:close()
local prefix=draw:sub(1,assert(draw:find("local c = newClient(who)",1,true))-1)
-- Give UIParent a logical rectangle reflecting each simulated interface scale.
prefix=prefix:gsub("local newClient = assert",[[swap("return 0, 1920, 0, 1080", "return 0, env.UIParent.width, 0, env.UIParent.height")
local newClient = assert]],1)
local client=assert(loadstring(prefix.."return newClient"))("Rumor",nil,"","tests/addon/widths.lua")
local function box(f)
    local l,r,t,b=f:GetLeft(),f:GetRight(),f:GetTop(),f:GetBottom()
    assert(l and r>l and t>b,"empty or unanchored "..tostring(f.text))
    return {l=l,r=r,t=t,b=b}
end
local function fits(a,b)
    return a.l>=b.l-1 and a.r<=b.r+1 and a.b>=b.b-1 and a.t<=b.t+1
end
local function apart(a,b)
    return a.r<=b.l+1 or a.l>=b.r-1 or a.t<=b.b+1 or a.b>=b.t-1
end
local function measure(f,name)
    local bounds=box(f)
    local controls,labels={},{}
    local function add(list,b,what)
        assert(fits(b,bounds),name.." outside the window: "..what)
        for _,prev in ipairs(list) do
            assert(apart(prev,b),name.." overlap: "..prev.what.." and "..what)
        end
        b.what=what
        list[#list+1]=b
    end
    local function visit(w)
        if not w:IsVisible() then return end
        if w.kind=="Button" or w.kind=="EditBox" then
            local control=box(w)
            control.owner=w
            add(controls,control,w.caption or w.kind)
        end
        for _,t in ipairs({w:GetRegions()}) do
            if t.kind=="FontString" and t:IsVisible() and t:GetText()~="" then
                local b=box(t)
                local words=t:GetText()
                if words=="No later test" or words:match("^Latest test: ") then
                    local color=assert(rawget(t,"kSetTextColor"))
                    local red=words=="Latest test: worked" and .49 or .91
                    assert(color[1]==red,"wrong color for "..words)
                end
                local width,height=b.r-b.l,b.t-b.b
                local wrap=not t.kSetWordWrap or t.kSetWordWrap[1]
                local lines=0
                for line in (words.."\n"):gmatch("(.-)\n") do
                    local current=""
                    lines=lines+1
                    for word in line:gmatch("%S+") do
                        local full=current=="" and word or current.." "..word
                        if wrap and current~="" and TEXTWIDTH(t,full)>width+1 then
                            lines=lines+1
                            current=word
                        else current=full end
                        assert(TEXTWIDTH(t,current)<=width+1,name.." too wide: "..words)
                    end
                end
                assert(lines*FONTOF(t)[2]*1.2<=height+2,name.." too tall: "..words)
                if w.kind=="Button" then assert(fits(b,box(w)),name.." button caption: "..words) end
                b.owner=w
                add(labels,b,words)
            end
        end
        for _,child in ipairs({w:GetChildren()}) do visit(child) end
    end
    visit(f)
    for _,b in ipairs(controls) do
        for _,t in ipairs(labels) do
            assert(b.owner==t.owner or apart(b,t),name.." button over text: "..b.what.." and "..t.what)
        end
    end
    assert(#labels>0,name.." empty")
end

local function run(scale,sw,sh)
    local c=client("Rumor")
    local e=c.env
    local fight=false
    e.UIParent.width,e.UIParent.height=sw/scale,sh/scale
    e.UIParent.GetEffectiveScale=function() return scale end
    e.GetScreenWidth=function() return e.UIParent.width end
    e.GetScreenHeight=function() return e.UIParent.height end
    e.geometry=true
    e.GetLocale=function() return "enUS" end
    e.InCombatLockdown=function() return fight end
    e.GetTime=e.time
    local scheduled={}
    e.C_Timer={After=function(_,fn) scheduled[#scheduled+1]=fn end}
    local function settle()
        for i=1,100 do
            if #scheduled==0 then return end
            table.remove(scheduled,1)()
        end
        error("timer loop")
    end
    local H
    local function event(event,...)
        H.boot.scripts.OnEvent(H.boot,event,...)
    end
    local function boot(report)
        H={}
        e.UDLBlackLedgerTestDB=report
        for line in io.lines("addon/UDLBlackLedgerTest/UDLBlackLedgerTest.toc") do
            if line:match("%.lua$") then
                setfenv(assert(loadfile("addon/UDLBlackLedgerTest/"..line)),e)("UDLBlackLedgerTest",H)
            end
        end
        e.UDLBlackLedgerTestReceiver(function(key,i,size)
            if key=="profile" then return 3,60 end
            if key=="settings" then return 12,scale,0,0 end
            if key=="counter" then return 0,0 end
            if key=="events" then return {} end
            if key=="show" and i==243 then return 1,1,1,1 end
        end)
        event("ADDON_LOADED","UDLBlackLedgerTest")
        event("PLAYER_LOGIN")
        settle()
    end
    local function open(input) e.SlashCmdList.UDLBLTEST(input) end
    local function find(text)
        for _,f in ipairs({H.window:GetChildren()}) do
            if f:IsVisible() and f.kind=="Button" and f.caption==text then return f end
        end
    end
    local function click(text)
        local b=assert(find(text),"Missing "..text.." on "..tostring(H.page))
        b.scripts.OnClick(b)
    end
    local states=0
    local function view(page,tag)
        local combat=page=="combat"
        local f=combat and H.combatBar or H.window
        assert(combat or H.page==page,tostring(H.page).." instead of "..page)
        assert(f:IsVisible(),page.." hidden")
        local k=scale*(f.kSetScale and f.kSetScale[1] or 1)
        assert(f:GetWidth()*k<=sw+.1 and f:GetHeight()*k<=sh+.1,page.." exceeds screen")
        measure(f,tag or page)
        if capture and sw==1920 then capture(tag or page,f,k,e) end
        states=states+1
    end
    boot()
    assert(not H.window or not H.window:IsShown())
    open()
    view("home","welcome")
    assert(H.window.scripts.OnDragStart and H.window.scripts.OnDragStop)
    assert(table.concat(e.UISpecialFrames,","):find(H.window:GetName(),1,true))
    click("Pick your code")
    view("codes")
    click("T1")
    click("Change code")
    click("T2")
    view("confirm")
    click("Cancel")
    assert(H.code=="T1")
    click("Choose a place")
    view("places")
    click("Alone")
    -- Exercise every branch of the question and reason layouts, including
    -- the longest words. Stub only external addon availability and the place.
    e.Auctionator,e.BountyHunter,e.AtlasLoot,e.Overlord={},{},{},{}
    local shown=0
    for index,place in ipairs(H.places) do
        e.game.kind=({[4]="party",[5]="raid",[6]="pvp"})[index] or "none"
        e.game.inInstance=index>=4
        open()
        click("Choose a place")
        click(place)
        for id,q in pairs(H.questions) do
            if q.place==index then
                open(tostring(id))
                assert(H.page=="question","missing question "..id)
                measure(H.window,"question "..id)
                click("No")
                assert(H.page=="reason")
                measure(H.window,"reason "..id)
                click("Back")
                shown=shown+1
            end
        end
    end
    assert(shown==64)
    e.game.kind,e.game.inInstance="none",false
    open()
    click("Choose a place")
    click("Alone")
    open("467")
    assert(H.page~="question" and H.page~="reason","wrong place")
    open("580")
    assert(H.page~="question" and H.page~="reason","machine question")
    open("group")
    view("group")
    open()
    local inspect=H.inspect
    -- The full client test exercises the actual scan. Pause here at the first progress message.
    H.inspect=function(copy,update)
        assert(copy)
        H.running=true
        update("Checking the screens. 12 / 219")
    end
    click("Scan the screens")
    view("scan")
    H.running=nil
    H.inspect=inspect
    H.note(7,219,0,0,0,0,0,0,e.time(),49,0,1,219,0,0,H.version)
    open()
    view("home")
    click("Start recording")
    assert(H.recording and H.started)
    view("home","recording")
    open("1089")
    view("question")
    click("Later")
    assert(H.verdict(1089)==3)
    open("1089")
    click("Not sure")
    assert(H.verdict(1089)==3)
    open("1089")
    click("No")
    view("reason")
    click(H.questions[1089].reasons[1])
    assert(H.verdict(1089)==2)
    open()
    click("My results")
    view("results")
    click("Scan details")
    view("summary")
    click("Back")
    click("Other checks")
    view("results","other-checks")
    local rows=H.review().rows
    for _=8,#rows,7 do click("More checks"); measure(H.window,"other checks") end
    click("More checks")
    click("+")
    view("detail")
    click("Back")
    click("Test it again")
    assert(H.page=="question")
    click("Yes")
    assert(H.verdict(1089)==1 and H.failures[1089])
    open()
    click("My results")
    view("results","retest")
    fight=true
    event("PLAYER_REGEN_DISABLED")
    open("1089")
    assert(not H.window:IsShown())
    view("combat")
    assert(H.combatBar.words:GetText():match("[1-9]%d* question"))
    local messages=#e.printed
    fight=false
    event("PLAYER_REGEN_ENABLED")
    assert(not H.window:IsShown() and #e.printed==messages+1)
    open()
    click("Finish")
    assert(not H.started and not H.recording)
    view("finish")
    click("Copy as text instead")
    view("copy")
    open()
    click("Finish")
    local reloads=0
    e.ReloadUI=function() reloads=reloads+1 end
    click("Save and reload")
    assert(reloads==1)
    view("reload")
    event("PLAYER_LOGOUT")
    local packed=assert(e.UDLBlackLedgerTestDB)
    fight=true
    boot(packed)
    assert(not H.window or not H.window:IsShown())
    fight=false
    event("PLAYER_REGEN_ENABLED")
    settle()
    view("send")
    assert(H.code=="T1" and not H.recording and H.verdict(1089)==1 and H.failures[1089])
    click("I sent it")
    event("PLAYER_LOGOUT")
    boot(e.UDLBlackLedgerTestDB)
    assert(not H.window or not H.window:IsShown(),"opened on ordinary reload")
    open()
    click("My results")
    click("How do I send it?")
    view("send","instructions")
    click("I cannot find the file")
    view("copy","text-fallback")
    e.UDLBlackLedgerTestSaveFailed=1
    open()
    view("message")
    click("Continue")
    e.game.kind,e.game.inInstance="party",true
    open()
    click("Start recording")
    assert(H.recording and H.notes[13]=="2")
    click("Choose a place")
    click("Dungeon")
    open("467")
    click("Yes")
    assert(H.verdict(467)==3 and H.page=="question")
    view("question","waiting-for-proof")
    H.rollEvidence()
    settle()
    assert(H.steps[467][1].answer==1 and H.steps[467][2].answer==1 and H.verdict(467)==3)
    open("467")
    view("question","dungeon")
    click("No")
    view("reason","dungeon-reasons")
    click("Try the step again")
    event("ZONE_CHANGED_NEW_AREA")
    assert(not H.window:IsShown(),"question remained through zoning")
    e.game.kind,e.game.inInstance="none",false
    H.record(false)
    boot(packed.."0")
    open()
    view("invalid")
    event("PLAYER_LOGOUT")
    assert(e.UDLBlackLedgerTestDB==packed.."0")
    -- Reopening Needs you prioritizes untouched questions, then Later,
    -- then Not sure. Each group keeps the original task and question order.
    boot()
    open()
    click("Pick your code")
    click("T1")
    click("Choose a place")
    click("Alone")
    local function showing(id)
        for _,t in ipairs({H.window:GetRegions()}) do
            if t:IsVisible() and t:GetText()==H.questions[id].question then return end
        end
        error("Needs you did not offer "..id)
    end
    showing(30)
    click("Not sure")
    showing(31)
    click("Later")
    showing(122)
    click("Not sure")
    click("X")
    open()
    click("Needs you 9")
    showing(124)
    -- Keep just the first six questions outstanding for this place.
    for id,q in pairs(H.questions) do
        if q.place==1 and id~=30 and id~=31 and id~=122 and id~=124 and id~=125 and id~=130 then
            H.step(id,#q.steps,2,2,1,#q.steps)
        end
    end
    click("Later")
    showing(125)
    click("Later")
    showing(130)
    click("X")
    event("PLAYER_LOGOUT")
    boot(e.UDLBlackLedgerTestDB)
    open()
    click("Choose a place")
    click("Alone")
    for _,id in ipairs({130,31,124,125,30,122}) do
        showing(id)
        click("No")
        click(H.questions[id].reasons[1])
    end
    -- A refused sound decides the helper's step before the player answers.
    -- The retest must give the accepted sample a new attempt of its own.
    boot()
    open()
    click("Pick your code")
    click("T1")
    local read,command=H.read,e.SlashCmdList.UDLBLACKLEDGER
    local serial,sound=0,2
    H.read=function(key,id,...)
        if key=="show" and id==30 then return serial,1,1,1,1,sound end
        return read(key,id,...)
    end
    e.SlashCmdList.UDLBLACKLEDGER=function(cmd)
        assert(cmd=="test wars")
        serial=serial+1
    end
    open("30")
    click("Show it")
    assert(H.verdict(30)==2 and not H.steps[30][2])
    open()
    click("My results")
    click("Test it again")
    sound=1
    click("Show it")
    click("Yes")
    assert(H.attempts[30]==2 and H.verdict(30)==1 and H.failures[30].attempt==1,
        "refused sound blocked a successful retest")
    H.read,e.SlashCmdList.UDLBLACKLEDGER=read,command
    -- After the first report was sent, a new answer makes it stale.
    -- Only confirming a fresh text handoff may acknowledge it without a reload.
    boot()
    open()
    click("Pick your code")
    click("T1")
    click("Finish")
    click("Copy as text instead")
    click("Back")
    click("I sent it")
    assert(H.notes[13]=="1" and not H.window:IsShown())
    open("1089")
    click("Yes")
    assert(H.notes[13]=="2")
    open()
    click("My results")
    click("How do I send it?")
    click("I sent it")
    assert(H.page=="finish" and H.notes[13]=="2")
    click("Copy as text instead")
    click("Back")
    assert(H.notes[13]=="2","Back alone marked the text sent")
    click("I sent it")
    assert(H.notes[13]=="1" and not H.window:IsShown(),"resending the text returned to Finish")
    print("Helper window",scale,states,"states")
end
run(.6,1920,1080)
run(2,1920,1080)
run(2,1280,720)
