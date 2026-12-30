-- Synthetic regression checks. Run from the repository root with Lua 5.1.
PAGESWAIT = true
local h = assert(io.open("tests/addon/panel.lua","rb"))
local source = h:read("*a"):gsub("\r\n","\n")
h:close()
local prefix = source:sub(1,assert(source:find("local vigil, morth, rumor = newClient",1,true))-1)
local newClient = assert(loadstring(prefix.."return newClient"))()
local c = newClient("Rumor")
local ns, G, pe = c.ns, c.ns.panel, c.ns.panelEnv
local db = pe.db
c.env.SlashCmdList.UDLBLACKLEDGER()
local failures, total = 0,0
local function test(name,fn)
    total=total+1
    local ok,why=pcall(fn)
    if not ok then failures=failures+1 end
    print(ok and "PASS" or "FAIL",name,why or "")
end
test("N3 legacy member text and reference migrate once",function()
    local v=newClient("Rumor")
    local g,d=v.ns.panel,v.ns.panelEnv.db
    d.typed={UDLBlackLedgerCouncilNote="Draft",UDLBlackLedgerNoteReference="REF",UDLBlackLedgerNoteMember="Vigil",UDLBlackLedgerDecisionNotes="Unknown"}
    v.env.SlashCmdList.UDLBLACKLEDGER()
    g.typedMade=nil;g.typedBack();g.openView("membernotes")
    assert(g.noteText:GetText()=="Draft" and g.noteRef:GetText()=="REF")
    assert(not d.typed.UDLBlackLedgerCouncilNote and not d.typed.UDLBlackLedgerNoteReference)
    g.noteText:SetText("");g.noteRef:SetText("");g.typedSave()
    g.typedMade=nil;g.typedBack()
    assert(g.noteText:GetText()=="" and g.noteRef:GetText()=="")
end)
test("N4 old review drafts are bounded",function()
    local v=newClient("Rumor")
    local g,d=v.ns.panel,v.ns.panelEnv.db
    v.env.SlashCmdList.UDLBLACKLEDGER();g.openView("membernotes")
    for i=1,60 do
        g.draftField(g.noteText,"member","gone"..i)
        g.noteText.udlSet(g.noteText,"word"..i)
    end
    g.typedSave()
    local n=0
    for k in pairs(d.typed) do if k:match("^review:member:") then n=n+1 end end
    assert(n<=30 and d.typed["review:member:gone60"]=="word60")
end)
test("N5 verified repaired and sparse undo",function()
    for _,d in ipairs({{souls={held=21},mentor=7},{shareLocation=false}}) do
        ns.restoreRecords(d,{souls={held=3}},1)
        assert(ns.undoRestore(d,2))
        assert((d.souls and d.souls.held==21 and not d.mentor) or d.shareLocation==false)
    end
end)
test("N6 signup after clock correction",function()
    local function stamp(t,old) return ns.decode(ns.buildSignup({id="x"},"Vigil","Tank","Coming","",t,nil,old)).signedAt end
    local prior=stamp(1000000)
    assert(stamp(999000,prior)==prior:gsub("000Z$","001Z"))
    assert(stamp(999000,prior:gsub("000Z$","999Z"))==stamp(1000001))
end)
test("Reject damaged undo without clearing records",function()
    for _,packed in ipairs({"t","sbad;","{","n8;","{ssouls;t}","{}","{sui;{}}","{sbroken;t}","{n1;t}"}) do
        local d={souls={held=21},judgments={one=true},backupPrevious={packed=packed}}
        local ok,msg=ns.undoRestore(d,1)
        assert(not ok and msg and d.souls.held==21 and d.judgments.one and d.backupPrevious)
    end
end)
test("Healthy restore and undo preserve settings",function()
    local d={souls={held=21},ui={a=true}}
    ns.restoreRecords(d,{souls={held=3}},1)
    local original=d.backupPrevious.packed
    d.backupPrevious.packed=ns.packRecords({souls={held=99}})
    assert(not ns.undoRestore(d,2) and d.souls.held==3 and d.backupPrevious)
    d.backupPrevious.packed=original
    assert(d.souls.held==3 and ns.undoRestore(d,2) and d.souls.held==21 and d.ui.a)
end)
test("Damaged partial paste and large IDs",function()
    local parts,code=ns.buildBackup({id=3570285000},"Rumor","2026-12-29")
    local status,data=ns.addBackupPart({restoreParts={check=code,parts=5}},parts[1],"Rumor")
    assert(status=="ready" and data.id==3570285000)
end)
test("Private sightings stay local even after opt-in",function()
    local v=newClient("Vigil")
    local g,p=v.ns.panel,v.ns.panelEnv
    local d=p.db
    v.ns.setFeature(d.ui,"sightings",true)
    d.ui.sightsMute=nil
    g.myMapSpot=function() return 1413,.432,.617 end
    g.guildOK=function() return true end
    g.nearby={Foe={name="Foe",lastSeen=v.env.time(),source="target"}}
    d.shareLocation=false
    g.sightClock={next=0}
    g.sightTick()
    assert(d.sights.foe and not p.courier.murmuring(),"private report queued")
    d.shareLocation=true
    g.nearby={}
    g.sightClock={next=0}
    g.sightTick()
    assert(not p.courier.murmuring(),"old private report queued")
    g.nearby={Foe={name="Foe",lastSeen=v.env.time(),source="target"}}
    g.sightClock={next=0}
    g.sightTick()
    assert(p.courier.murmuring(),"new shared report missing")
    d.shareLocation=false
    local sent=0
    v.env.C_ChatInfo.SendAddonMessage=function() sent=sent+1 end
    p.courier.whisperLow(20)
    assert(sent==0 and not p.courier.murmuring(),"queued report survived withdrawal")
    d.ui.pauseInPvP=true
    d.shareLocation=true
    v.env.UnitIsPVP=function() return true end
    g.nearby={Other={name="Other",lastSeen=v.env.time(),source="target"}}
    g.sightClock={next=0}
    g.sightTick()
    assert(not p.courier.murmuring(),"sent while flagged before the next map update")
end)
test("Bounded tab history",function()
    for i=1,20 do G.openTab("settings");G.openTab("home") end
    assert(#G.history<=30)
end)
test("Member changes isolate notes and references",function()
    ns.setFeature(db.ui,"merges",false)
    G.openTab("council"); G.openView("membernotes")
    G.noteMember:SetText("Vigil")
    G.noteText.udlSet(G.noteText,"Vigil only")
    G.noteRef.udlSet(G.noteRef,"VIGIL123")
    G.noteMember:SetText("Morth")
    assert(G.noteText:GetText()=="" and G.noteRef:GetText()=="")
    G.typedSave()
    G.noteMember:SetText("Vigil")
    assert(G.noteText:GetText()=="Vigil only" and G.noteRef:GetText()=="VIGIL123")
    c.click("Add note")
    assert(db.councilNotes.vigil and G.noteRef:GetText()=="")
end)
test("Consent survives automatic join",function()
    local d={}
    local b=ns.talkBook(d)
    b.people.amber={name="Amber",status="Do not contact",changed=5}
    b.people.bone={name="Bone",status="New",changed=5}
    ns.talkJoin(d,{Amber={},Bone={}},10)
    assert(b.people.amber.status=="Do not contact" and b.people.bone.status=="Joined")
end)
test("Hidden notices do not send a read receipt",function()
    local v=newClient("Vigil")
    local p,g=v.ns.panelEnv,v.ns.panel
    v.env.SlashCmdList.UDLBLACKLEDGER()
    g.openView("guildnotices")
    v.env.UDLBlackLedgerFrame:Hide()
    local j=v.ns.buildGuildNotice({author="Rumor",text="Test",clock=v.env.time()})
    local r=v.ns.decode(j)
    v.ns.receiveHall(p.db,j,r,"Rumor","Vigil",p.roster)
    local function read() return ((p.db.noticeReads or {})[r.id] or {}).vigil end
    g.refreshNotices()
    assert(not read(),"hidden read")
    g.openWindow();g.openView("guildnotices")
    assert(read(),"visible unread")
end)
test("Keep focus on an empty search",function()
    G.openTab("home")
    G.find:SetText("xyzqqq54321")
    local old=G.find.ClearFocus
    local lost=false
    G.find.ClearFocus=function() lost=true end
    G.find.scripts.OnEnterPressed(G.find)
    G.find.ClearFocus=old
    G.goClose()
    assert(not lost)
end)
test("No repeated tab or missing shortcut history",function()
    G.openTab("guild")
    for i=1,35 do G.openTab("settings") end
    G.goBack()
    assert(G.nav.tab=="guild")
    c.env.UDLBlackLedger_OpenWarRoom()
    G.goBack()
    assert(G.nav.tab=="guild")
end)
test("Old personal pin stays when first tracking failed",function()
    local v=newClient("Vigil")
    local g=v.ns.panel
    local pin={uiMapID=1,position={x=.123,y=.34}}
    v.env.C_Map={GetUserWaypoint=function() return pin end,SetUserWaypoint=function(p) pin=p end}
    v.env.UiMapPoint={CreateFromCoordinates=function(m,x,y) return {uiMapID=m,position={x=x,y=y}} end}
    assert(g.trackPlace({name="Foe",mapID=1,x=.7,y=.5})=="yours" and pin.position.x==.123)
end)
test("Combat close cancels pending restoration",function()
    G.combatHidden=true
    c.env.SlashCmdList.UDLBLACKLEDGER()
    assert(not G.combatHidden and not c.env.UDLBlackLedgerFrame:IsShown())
    G.openWindow()
end)
test("Tour waits for setup to finish",function()
    local v=newClient("Vigil")
    local g,d=v.ns.panel,v.ns.panelEnv.db
    v.env.SlashCmdList.UDLBLACKLEDGER()
    v.ns.setFeature(d.ui,"tour",true)
    g.tour,d.ui.tourOffered,d.ui.tourDone=nil,nil,nil
    g.setupFrame=v.env.CreateFrame("Frame")
    g.setupFrame:Show()
    g.tourOffer()
    assert(not d.ui.tourOffered)
    g.setupFrame:Hide()
    g.tourOffer()
    assert(d.ui.tourOffered)
end)
test("Damaged parts can be replaced",function()
    local parts,code=ns.buildBackup({text=("a"):rep(21000)},"Rumor","2026-12-29")
    local d={restoreParts={check=code,count=2,parts={[2]={}}}}
    assert(ns.addBackupPart(d,parts[1],"Rumor")=="need")
    assert(ns.addBackupPart(d,parts[2],"Rumor")=="ready")
end)
test("Same-size replacement resets loot votes, reorder does not",function()
    local v=newClient("Rumor")
    local g=v.ns.panel
    v.env.game.party={"Al","Ben"}
    g.groupReset();g.groupTick()
    local b=g.groupBook()
    assert(b.size==3)
    b.loot={rule=next(v.ns.LOOT_RULES),mine=true,agree={[b.token]=true,Al=true,Ben=true}}
    v.env.game.party={"Ben","Al"};g.groupTick()
    assert(v.ns.lootCount(b)==3)
    v.env.game.party={"Ben","Cara"};g.groupTick()
    assert(v.ns.lootCount(b)==1 and b.again)
end)
test("Private attack mark has zone only",function()
    local v=newClient("Vigil")
    local g,p=v.ns.panel,v.ns.panelEnv
    local report
    p.courier.broadcast=function(j) report=v.ns.decode(j) end
    g.myMapSpot=function() return 1424,.4,.5 end
    g.zoneName=function() return "Hillsbrad" end
    g.guildOK=function() return true end
    p.db.shareLocation=false
    g.markGank("attacked","Enemy")
    assert(report and report.zone=="Hillsbrad" and not report.map and not report.x and not report.y)
    p.courier.murmur("discard")
    g.shareAnswer(false);g.shareAnswer(true)
    assert(not p.courier.murmuring())
end)
test("Member draft survives practice persona change",function()
    local v=newClient("Rumor")
    local g,p=v.ns.panel,v.ns.panelEnv
    v.env.SlashCmdList.UDLBLACKLEDGER()
    g.openView("membernotes")
    g.noteMember:SetText("Vigil")
    g.noteText.udlSet(g.noteText,"Personal draft")
    g.noteRef.udlSet(g.noteRef,"PERSONAL")
    if not g.practiceShown() then g.practiceSwitch() end
    assert(g.startPractice("officer"))
    assert(g.practice)
    g.noteMember:SetText("Morth")
    g.noteText.udlSet(g.noteText,"Practice only")
    g.endPractice()
    g.openView("membernotes")
    g.noteMember:SetText("Vigil")
    assert(g.noteText:GetText()=="Personal draft" and g.noteRef:GetText()=="PERSONAL")
end)
test("Page reset keeps sharing choices",function()
    local ui={features={sightings=false},sightsMute=true,pauseInPvP=true}
    ns.pageReset(ui,{},{"Feature switches","Enemy intelligence","Guild Map"})
    assert(ui.sightsMute and ui.pauseInPvP and ui.features.sightings==false)
end)
test("Guest opt-out checked when the prompt is clicked",function()
    local v=newClient("Rumor")
    local g,d=v.ns.panel,v.ns.panelEnv.db
    local box
    g.playOn=function() return true end
    v.ns.guestDue=function() return "after",{name="Amber"},{title="Trial",kind="Raid"} end
    v.ns.eventTitle=function() return "Trial" end
    g.askOne=function(b) box=b;return b end
    g.askDone=function() end
    g.guestTick()
    v.ns.talkBook(d).people.amber={name="Amber",status="Do not contact",changed=5}
    local count=#v.env.chat
    box.buttons[1][2]()
    box.buttons[2][2]()
    assert(#v.env.chat==count,"contacted opted-out guest")
end)
test("Practice chronicle and scene isolation",function()
    local v=newClient("Rumor")
    local g,p=v.ns.panel,v.ns.panelEnv
    v.env.SlashCmdList.UDLBLACKLEDGER()
    if not g.practiceShown() then g.practiceSwitch() end
    p.refreshChronicle()
    p.chronicleEditor.udlSet(p.chronicleEditor,"Real report")
    assert(g.startPractice("officer"))
    p.refreshChronicle()
    assert(p.chronicleEditor:GetText()~="Real report","real chronicle exposed")
    p.chronicleEditor.udlSet(p.chronicleEditor,"Test report")
    g.sermonMake()
    g.sermonScene(0)
    local i,officer=g.sceneAt,p.db
    g.sermonBox.text.udlSet(g.sermonBox.text,"Officer scene")
    assert(g.playAs("knight"))
    g.sermonScene(0)
    assert(g.sermonBox.text:GetText()~="Officer scene" and officer.sceneDrafts[i].text=="Officer scene")
    g.endPractice()
    p.refreshChronicle()
    assert(p.chronicleEditor:GetText()=="Real report")
end)
test("Disabling sightings stops movement and alerts",function()
    local v=newClient("Vigil")
    local g,d=v.ns.panel,v.ns.panelEnv.db
    local n=0
    g.trackMove=function() n=n+1 end
    d.ui.tracked="Foe"
    v.ns.setFeature(d.ui,"sightings",false)
    g.onSights({{name="Foe"}})
    assert(n==0)
    v.ns.setFeature(d.ui,"sightings",true)
    g.onSights({{name="Foe"}})
    assert(n==1)
end)
local function plan(who)
    local rns=ns
    local rule, picks, perBranch, legacy = rns.PICK_RULES.Initiate, {}, {0, 0, 0}, 0
    local function pickWhere(want)
        for _, id in ipairs(rns.pickable("Initiate")) do
            local q = rns.catalog[id]
            if #picks < rule.picks and want(q) then
                local seen = false
                for _, p in ipairs(picks) do if p == id then seen = true end end
                if not seen then
                    picks[#picks+1] = id
                    local br = rns.branchOf(q.activity)
                    perBranch[br] = perBranch[br] + 1
                    if q.activity == "Legacy" then legacy = legacy + 1 end
                end
            end
        end
    end
    pickWhere(function(q) return q.activity == "Legacy" and legacy < rule.legacy end)
    pickWhere(function(q) return perBranch[rns.branchOf(q.activity)] < rule.perBranch end)
    pickWhere(function() return true end)
    local chosen, electives, favor, grew = {}, {}, 0, true
    local need = rns.pathTarget("Initiate", true).oath
    while favor < need and grew do
        grew = false
        for _, id in ipairs(rns.questsFor("Initiate", "Elective")) do
            if favor < need and not chosen[id] and rns.treeCanAdd("Initiate", id, chosen) then
                chosen[id] = true; electives[#electives+1] = id; favor = favor + rns.catalog[id].favor; grew = true
            end
        end
    end

    return rns.buildPlan({rank="Initiate",character=who,picks=picks,electives=electives}),electives[1]
end
local a,q=plan("Vigil")
local b=plan("Ghoul")
db.received={}
db.petitions={}
for i,json in ipairs({a,b}) do
    local r=ns.decode(json)
    db.received[r.draftId]={plan=json,asCouncil=true,character=r.character,rank="Initiate",receivedAt=i}
    local j={schema="udl.deed-petition",version=1,character=r.character,rank="Initiate",draftId="D"..i,questId=q,evidence="Synthetic",status="Submitted",authority="Unverified manual record"}
    db.petitions[ns.petitionKey(j)]={json=ns.toJson(j),character=r.character,rank=j.rank,draftId=j.draftId,questId=q,receivedAt=i,pathApproved=true}
end
ns.setFeature(db.ui,"pathreview",true)
for _,key in ipairs({"council","deeds"}) do
    test(key.." review is bound to its original record",function()
        local body=key=="council" and pe.decisionNotes or pe.deedNotes
        local ref=key=="council" and pe.referenceInput or pe.deedReference
        local act=key=="deeds" and "Ask for a fix" or nil
        G.openTab("council");G.openView(key)
        c.line("Vigil",act)
        body.udlSet(body,"Vigil only");ref.udlSet(ref,"VIGIL123")
        c.back();c.line("Ghoul",act)
        assert(body:GetText()=="" and ref:GetText()=="","another applicant inherited text")
        G.typedSave()
        c.back();c.line("Vigil",act)
        assert(body:GetText()=="Vigil only" and ref:GetText()=="VIGIL123","draft lost")
        c.back()
    end)
end
print(total, "checks",failures,"failures")
assert(failures==0)
