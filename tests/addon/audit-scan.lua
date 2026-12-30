-- Synthetic saved settings and member drafts, Lua 5.1 from the repository root.
PAGESWAIT = true
local f = assert(io.open("tests/addon/panel.lua","rb"))
local src = f:read("*a"):gsub("\r\n","\n")
f:close()
src = src:sub(1,assert(src:find("local vigil, morth, rumor = newClient",1,true))-1)
local count
src,count = src:gsub('    c.event%("ADDON_LOADED", "UDLBlackLedger"%)', [[
    env.UDLBlackLedgerCharDB = saved
    env.UDLBlackLedgerAccountDB = account
    c.event("ADDON_LOADED", "UDLBlackLedger")
]],1)
assert(count == 1)
local make = assert(loadstring("local saved, account = ...\n"..src.."return newClient"))
local function login(db, account)
    local c = make(db, account)("Rumor")
    local g = c.ns.panel
    g.nav = {tab = "home"}
    g.openWindow()
    g.layout()
    assert(not g.netBad.window and not g.lookFailed)
    return c,g
end

local shared = {shared=true,ui={scale="big",textSize={},notices=7,opacity=0/0,sounds=false,fonts="Guild"}}
local db = {judgments={},ui={scale=1.1,textSize=13,opacity=.8,palette="redgreen",notices={records=false}}}
local client,G = login(db,shared)
assert(db.ui.scale==1.1 and db.ui.textSize==13 and db.ui.opacity==.8 and db.ui.sounds==false)
assert(db.ui.notices.records==false and db.ui.palette=="redgreen")
shared.ui={scale=math.huge,textSize=200,opacity=-1}
G.loadShared()
assert(db.ui.scale==1.1 and db.ui.textSize==13 and db.ui.opacity==.8)
shared.ui={scale=1.3,textSize=14,opacity=.7}
shared.unset={palette=true}
G.loadShared()
assert(db.ui.scale==1.3 and db.ui.textSize==14 and db.ui.opacity==.7 and db.ui.palette==nil)
shared.ui={}
shared.unset={scale=true,textSize=true}
G.loadShared()
assert(db.ui.scale==1.3 and db.ui.textSize==14)
G.layout()
print("PASS F-21-040 shared settings at login, repair, valid overrides and resets")

local function notes(c,g)
    c.ns.setFeature(c.ns.panelEnv.db.ui,"merges",false)
    g.openTab("council")
    g.openView("membernotes")
    assert(not g.netBad.membernotes)
end
local function selectMember(g,name,body,ref)
    g.noteMember:SetText(name)
    assert(g.noteText:GetText()==body and g.noteRef:GetText()==ref, "draft mismatch for ["..name.."]")
end
local function typeDraft(g,body,ref)
    g.noteText.udlSet(g.noteText,body)
    g.noteRef.udlSet(g.noteRef,ref)
end

-- A single failing case must not hide the other recheck results.
local failures = 0
local function recheck(id,fn)
    local ok,why=pcall(fn)
    print(ok and "PASS" or "FAIL",id,why or "")
    if not ok then failures=failures+1 end
end
recheck("R-1 departed history stays readable and separate",function()
    local c,g=login({},{}); notes(c,g)
    local d=c.ns.panelEnv.db
    d.councilNotes={gone={{member="Gone",author="Rumor",text="Prior note",at="2026-12-01T10:00:00.000Z"}}}
    d.conduct={away={{reason="Prior warning",reference="REF",recordedAt="2026-12-01T10:00:00.000Z"}}}
    local text
    g.notesDetails=function(t) text=t end
    g.noteMember:SetText("Vigil");typeDraft(g,"Vigil private","V")
    g.noteMember:SetText("Gone");g.refreshNotes()
    assert(text:find("Prior note",1,true),"missing note")
    assert(g.noteText:GetText()=="" and g.noteRef:GetText()=="","previous editor leaked")
    assert(not pcall(g.reviewCheck,g.noteText,"member","gone"))
    g.noteMember:SetText("Away");g.refreshNotes()
    assert(text:find("Prior warning",1,true),"missing warning")
    selectMember(g,"Vigil","Vigil private","V")
end)
recheck("R-2 prefix, reference edit and existing draft",function()
    local c,g=login({},{}); notes(c,g)
    local p=c.ns.panelEnv
    p.roster.Vig={rank="Squire",online=true}
    selectMember(g,"","","");typeDraft(g,"pending","A")
    for _,name in ipairs({"V","Vi","Vig","Vigi","Vigil"}) do selectMember(g,name,"pending","A") end
    g.typedSave()
    assert(not p.db.typed["review:member:vig"])
    g.noteRef.udlSet(g.noteRef,"B")
    selectMember(g,"Vig","","")
    selectMember(g,"Vigil","pending","B")
    selectMember(g,"","","");typeDraft(g,"next","C")
    selectMember(g,"Vig","next","C")
    selectMember(g,"Vigil","pending","B")
    selectMember(g,"","next","C")
end)
recheck("R-3 partial and departed legacy names",function()
    for _,name in ipairs({"Vigi","Gone"}) do
        local c,g=login({typed={UDLBlackLedgerNoteMember=name,UDLBlackLedgerCouncilNote="legacy",UDLBlackLedgerNoteReference="old"}},{})
        notes(c,g)
        selectMember(g,"","legacy","old")
        selectMember(g,"Vigil","legacy","old")
        g.typedSave()
        local saved=c.ns.panelEnv.db.typed
        assert(not saved["review:member:"..name:lower()] and not saved.UDLBlackLedgerCouncilNote)
    end
end)
assert(failures==0,"member notes recheck failed")

notes(client,G)
selectMember(G,"","","")
typeDraft(G,"No member yet","UNASSIGNED")
assert(not pcall(G.reviewCheck,G.noteText,"member",G.memberName()))
assert(not pcall(G.reviewCheck,G.noteRef,"memberRef","vigil"))
selectMember(G,"Vi","No member yet","UNASSIGNED")
selectMember(G,"Vigll","No member yet","UNASSIGNED")
selectMember(G,"Vigil","No member yet","UNASSIGNED")
selectMember(G,"","No member yet","UNASSIGNED")
selectMember(G,"Vigil","No member yet","UNASSIGNED")
typeDraft(G,"Vigil only","VIGIL")
selectMember(G,"  ","","")
typeDraft(G,"No member yet","UNASSIGNED")
selectMember(G,"Vigil","Vigil only","VIGIL")
selectMember(G,"Morth","No member yet","UNASSIGNED")
selectMember(G,"","No member yet","UNASSIGNED")
selectMember(G,"VIGIL","Vigil only","VIGIL")
selectMember(G,"","No member yet","UNASSIGNED")
G.typedSave()
local reloaded = client.ns.unpackRecords(client.ns.packRecords(db))
local c,g = login(reloaded,{})
notes(c,g)
selectMember(g,"","No member yet","UNASSIGNED")
selectMember(g,"Morth","No member yet","UNASSIGNED")
selectMember(g,"Vigil","Vigil only","VIGIL")
selectMember(g,"","No member yet","UNASSIGNED")
if not g.practiceShown() then g.practiceSwitch() end
assert(g.startPractice("officer"))
notes(c,g)
selectMember(g,"","","")
typeDraft(g,"Practice only","PRACTICE")
g.endPractice()
notes(c,g)
selectMember(g,"","No member yet","UNASSIGNED")
typeDraft(g,"","")
selectMember(g,"Vigil","Vigil only","VIGIL")
selectMember(g,"","","")
print("PASS Unassigned note and reference isolated across selection, reload, practice and clear")
