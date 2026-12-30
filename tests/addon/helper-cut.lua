-- Reproduce the six column widths reported by the first in-game scan with made-up members.
local f=assert(io.open("tests/addon/draw.lua"))
local src=f:read("*a")
f:close()
src=src:sub(1,assert(src:find("if AFTER then",1,true))-1)
local g,ns,p,e=assert(loadstring(src.."return G,ns,pe,env"))("Rumor",nil,"","tests/addon/widths.lua")
local ui=p.db.ui
for _,feature in ipairs(ns.FEATURES) do
    local k=feature.key
    ns.setFeature(ui,k,k~="stream" and k~="streamer" and k~="merges" and k~="starter")
end
ui.tourDone,ui.tourOffered=true,true

local failures={}
local function check(ok,label)
    if not ok then failures[#failures+1]=label end
end
local function open(key)
    g.openView(key)
    g.layout()
    p.refresh()
end
local function room(fs,need,label)
    local width=fs:GetRight()-fs:GetLeft()
    check(width>=need,label.." has "..width.." and needs "..need)
end
local function hover(rows,key)
    local member
    for _,r in ipairs(rows) do
        if r:IsVisible() then
            if type(r.member)=="string" then member=r
            else check(not r.cells.name.udlFullOnHover,key.." group is not a member") end
        end
    end
    local seen={}
    for field,fs in pairs(assert(member,key).cells) do
        fs:SetText("SyntheticLongMember-SyntheticRealm-"..field)
    end
    e.GameTooltip={SetOwner=function() end,AddLine=function(_,s) seen[s]=true end,
        AddDoubleLine=function(_,_,s) seen[s]=true end,Show=function() end,Hide=function() end}
    member:GetScript("OnEnter")(member)
    for field,fs in pairs(member.cells) do
        local full="SyntheticLongMember-SyntheticRealm-"..field
        assert(seen[full],key.." hover lost full text for "..field)
        check(fs.udlFullOnHover,key.." hover was not signalled for "..field)
    end
end

open("ranks")
local spec=g.lsRanks("ranks")
for i=1,24 do spec.rows[#spec.rows+1]=spec.rows[1] end
g.lsDrawPane("ranks",spec)
room(g.lsPane("ranks").rows[1].cols[1],129,"Ranks Who with scrollbar")

open("roster")
local width=g.rosterArea:GetWidth()-4
local name,level=145.25/width,27.25/width
ui.rosterWidths={name=name,level=level,class=.45-name-level}
g.drawRoster(g.rosterLast[1],g.rosterLast[2])
room(g.rosterHeads[2].text,26,"Roster Level")
room(g.rosterHeads[6].text,63,"Roster Black Ledger")
hover(g.rosterRows,"Roster")
local before=g.rosterWidths().name.w
local grip=g.rosterHeads[2].grip
grip:GetScript("OnMouseDown")(grip)
g.rosterDragTo(g.rosterDrag.x-60)
grip:GetScript("OnMouseUp")(grip)
check(math.abs(g.rosterWidths().name.w-before)<.0001,"Dragging Level/Class moved Name")
room(g.rosterHeads[2].text,26,"Roster Level after drag")

open("watch")
room(g.watchTable.heads[5].text,63,"Watch Black Ledger")
hover(g.watchTable.rows,"Watch")
assert(#failures==0,table.concat(failures,"\n"))
print("Ranks, roster and watch label checks passed")
