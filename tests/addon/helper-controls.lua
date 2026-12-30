-- Synthetic live controls. Run the Ledger's real handlers and the helper's
-- adjacent snapshots. Neither the protocol nor the test reads a draft.
PAGESWAIT=true
local f=assert(io.open("tests/addon/panel.lua","rb"))
local s=f:read("*a"):gsub("\r\n","\n")
f:close()
local cut=assert(s:find("local vigil, morth, rumor = newClient",1,true))
local c=assert(loadstring(s:sub(1,cut-1).."return newClient('Rumor')"))()
local e,p,g=c.env,c.ns.panelEnv,c.ns.panel
e.geometry=true
e.InCombatLockdown=function() return false end
e.GetTime=e.time
g.nav={tab="home"}
g.openWindow()
local H={}
for _,file in ipairs({"Checks","Tasks","Results","Evidence","Controls"}) do
    setfenv(assert(loadfile("addon/UDLBlackLedgerTest/"..file..".lua")),e)("UDLBlackLedgerTest",H)
end
H.code,H.started="T1",e.time()
H.actualPlace=function() return 1 end
-- The live receiver attaches edit hooks only when a recording begins.
assert(g.observeNotes)
g.observeNotes()
local prior
local function sample()
    local now=assert(g.helperEvents())
    if prior then H.playProof(prior,now,{},1) end
    prior=now
end
local function reset()
    H.steps,H.attempts,g.playFacts={},{},{}
    prior=nil
    sample()
end
local function expect(id,first,second)
    local steps=H.steps[id]
    assert(steps and steps[1].answer==first and steps[2].answer==second,
        ("check %d expected %d/%d"):format(id,first,second))
end

local area,list=e.UDLBlackLedgerCouncilNoteScroll,e.UDLBlackLedgerMemberNotesScroll
local box=g.noteText
local range,other=0,0
area.GetVerticalScrollRange=function() return range end
list.GetVerticalScrollRange=function() return other end
local function bar()
    local on
    return {SetShown=function(_,value) on=value end,IsVisible=function() return on end}
end
area.ScrollBar,list.ScrollBar=bar(),bar()
list.ScrollBar:SetShown(false)
g.openView("membernotes")
p.views.membernotes:Show()
area:Show()
list:Show()
local function edit(n,shown)
    box:SetText(n>0 and ("Synthetic\n"):rep(12) or "")
    range=n
    area.scripts.OnScrollRangeChanged(area,0,n)
    if shown~=nil then area.ScrollBar:SetShown(shown) end
    local read=box.GetText
    box.GetText=function() error("draft access") end
    sample()
    box.GetText=read
end
reset()
edit(8)
expect(1490,1,3)
sample()
edit(0)
expect(1490,1,1)
reset()
edit(8,false)
expect(1490,2,3)
reset()
edit(8)
edit(0,true)
expect(1490,1,2)
reset()
list.ScrollBar:SetShown(true)
edit(8)
expect(1490,2,3)
other=12
reset()
edit(8)
assert(not H.steps[1490],"a genuinely long history is ambiguous")
other=0
list.ScrollBar:SetShown(false)
reset()
edit(8)
area.scripts.OnHide(area)
edit(0)
expect(1490,1,3)
reset()
edit(8)
box.scripts.OnTextChanged(box,false)
edit(0)
expect(1490,1,3)
reset()
edit(8)
prior=nil
edit(0)
assert(H.verdict(1490)==3,"a gap paired two visits")

g.startPacing()
local ui,shield=p.db.ui,g.miniBar
local x,left=500,400
ui.miniStyle="emblem"
ui.pieces={pill={locked=false}}
e.GetCursorPosition=function() return x,300 end
e.UIParent.GetEffectiveScale=function() return 1 end
shield.GetLeft=function() return left end
shield.GetBottom=function() return 250 end
shield.GetEffectiveScale=function() return 1 end
p.frame:Hide()
g.refreshMiniBar()
local function drag(move,cancel)
    x,left=500,400
    shield.scripts.OnDragStart(shield)
    x=600
    if move then left=500 end
    if cancel then g.cancelDrag() else shield.scripts.OnDragStop(shield) end
end
local function click()
    shield.scripts.OnClick(shield)
    sample()
end
reset()
drag(true)
sample()
expect(1502,1,3)
sample()
click()
expect(1502,1,1)
p.frame:Hide()
reset()
drag(true)
click()
expect(1502,1,1)
p.frame:Hide()
reset()
drag(false)
sample()
expect(1502,2,3)
reset()
drag(true)
local toggle=g.setMinimized
g.setMinimized=function() end
click()
g.setMinimized=toggle
expect(1502,1,2)
reset()
drag(true,true)
click()
assert(not H.steps[1502],"a cancelled drag counted")
p.frame:Hide()
reset()
ui.pieces.pill.locked=true
drag(true)
click()
assert(not H.steps[1502],"a locked drag counted")
p.frame:Hide()
reset()
ui.pieces.pill.locked=false
drag(true)
g.playFacts.shieldAt=e.time()-61
click()
expect(1502,1,3)
p.frame:Hide()
reset()
drag(true)
sample()
prior=nil
sample()
click()
expect(1502,1,3)
print("Member Notes arrows and shield input, failure and interrupted cases passed")
