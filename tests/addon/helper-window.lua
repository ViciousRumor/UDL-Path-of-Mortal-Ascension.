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
    local clickClock = 100
    e.GetTime=function() return clickClock end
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
        clickClock = clickClock + 1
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
        for _,st in ipairs(H.checklist) do
            if st.place==index then
                open(st.key)
                assert(H.page=="question","missing step "..st.key)
                measure(H.window,"step "..st.key)
                click("Problem")
                assert(H.page=="reason")
                measure(H.window,"reason "..st.key)
                click("Back")
                shown=shown+1
            end
        end
    end
    assert(shown==45)
    e.game.kind,e.game.inInstance="none",false
    open()
    click("Choose a place")
    click("Alone")
    open("467")
    assert(H.page~="question" and H.page~="reason","wrong place")
    open("1461")
    assert(H.page~="question" and H.page~="reason","retired check")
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
    click("Problem")
    view("reason")
    click(H.partLabel[1089])
    assert(H.verdict(1089)==2)
    assert(H.verdict(144)==3)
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
    click("Back")
    click("Test it again")
    assert(H.page=="question")
    click("Works")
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
    view("question","dungeon")
    click("Problem")
    view("reason","dungeon-reasons")
    click("Back")
    event("ZONE_CHANGED_NEW_AREA")
    assert(not H.window:IsShown(),"question remained through zoning")
    e.game.kind,e.game.inInstance="none",false
    H.record(false)
    boot(packed.."0")
    open()
    view("invalid")
    event("PLAYER_LOGOUT")
    assert(e.UDLBlackLedgerTestDB==packed.."0")
    -- Reopening Needs you prioritizes untouched steps, then Later,
    -- then Not sure, keeping step order within each group.
    boot()
    open()
    click("Pick your code")
    click("T1")
    click("Choose a place")
    click("Alone")
    local function showing(stepKey)
        for _,t in ipairs({H.window:GetRegions()}) do
            if t:IsVisible() and t:GetText() and t:GetText():find("STEP "..stepKey.." ",1,true) then return end
        end
        error("Needs you did not offer step "..stepKey)
    end
    showing("1.1")
    click("Not sure")
    showing("1.2")
    click("Later")
    showing("1.3")
    click("Not sure")
    click("X")
    open()
    click("Needs you 45")
    showing("1.4")
    -- Mark steps 1.7..1.17 done so only 1.1..1.6 remain in Alone.
    for idx=7,17 do
        for _,p in ipairs(H.checklist[idx].parts) do H.step(p[1],1,2,1,0,1) end
    end
    click("Later")
    showing("1.5")
    click("Later")
    showing("1.6")
    click("X")
    event("PLAYER_LOGOUT")
    boot(e.UDLBlackLedgerTestDB)
    open()
    click("Choose a place")
    click("Alone")
    for _,key in ipairs({"1.6","1.2","1.4","1.5","1.1","1.3"}) do
        showing(key)
        click("Works")
    end
    -- Step 1.3 Show it runs the voice sample cleanly.
    boot()
    open()
    click("Pick your code")
    click("T1")
    local read,command=H.read,e.SlashCmdList.UDLBLACKLEDGER
    local serial,sound=0,1
    H.read=function(key,id,...)
        if key=="show" and id==122 then return serial,1,1,1,1,sound end
        return read(key,id,...)
    end
    e.SlashCmdList.UDLBLACKLEDGER=function(cmd)
        assert(cmd=="test voice")
        serial=serial+1
    end
    open("1.3")
    click("Show it")
    click("Works")
    assert(H.verdict(122)==1)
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
    click("Works")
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
