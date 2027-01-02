-- Synthetic report only. The window can explain missing readings without
-- asking a tester to confirm something the helper was supposed to measure.
local H={}
for _,name in ipairs({"Checks","Tasks","Results","Lines","Inspect","Evidence","Review"}) do
    assert(loadfile("addon/UDLBlackLedgerTest/"..name..".lua"))("UDLBlackLedgerTest",H)
end
time=function() return 1780000000 end
IsInInstance=function() return false,"none" end
H.code="T1"
H.read=function(op,i)
    assert(op=="title","review started another reading")
    if i==2 then error("Private data") end
    return "Words and names"
end
local function find(rows,id)
    for _,r in ipairs(rows) do if r.id==id then return r end end
end
local initial=H.review()
assert(#initial.rows==238 and H.problemCount()==0)
for _,r in ipairs(initial.rows) do
    assert(not r.title:match("^Check %d+$"),r.id)
    assert(#r.title<=36,r.title)
    assert(#r.status<=42,r.status)
    assert((H.groups[r.id]~="D" or (H.stepOf and H.stepOf[r.id])) and H.groups[r.id]~="E")
    assert((r.action=="question")== (H.groups[r.id]=="A" or (H.groups[r.id]=="D" and H.stepOf and H.stepOf[r.id]~=nil)))
end
assert(find(initial.rows,94).status=="Not tested: tooltip not verified")
assert(not find(H.review(4).rows,30).status:find("Your turn"))
assert(find(initial.rows,397).status=="Helper: waiting for a guildmate")
H.note(60000,1,1)
H.note(60577,3,5)
H.note(15,9,3)
H.note(7,1,1,1,1,2,1,2,time(),24,0,1,4,1,0,H.version)
H.note(1101,1,13,0,1,0,0,0,0,0,0,0,1,3,42,0,0,24,16)
H.note(1502,2,9,-2,0,0,0,0,0,0,1,0,1)
H.note(1103,3,13,-1,0,1)
H.note(1104,4,13,-5,0,6)
H.note(5,1,2,0)
H.mark(238,1,2)
H.add(1,"E1,2:B3,4")
H.add(1,"X2,9,1,3")
local a=H.review()
assert(#a.problems==3 and #a.problems==H.problemCount())
assert(a.problems[1].title:find("Words and names") and a.problems[1].title:find("13"))
assert(a.problems[1].saw:find("24 high, room 16"))
assert(a.problems[2].title=="Screen 2  size 9" and not a.problems[2].saw:find("Private"))
assert(find(a.rows,577).status:find("parse") and not find(a.rows,577).done)
local words=table.concat(a.counts," ")
for _,k in ipairs({"Rank 1","Captures 2","Own order","Media failures 1","Helper errors 2","missing link","read error"}) do
    assert(words:find(k,1,true),words)
end
do
    local old=H.notes[1101]
    H.note(1101,1,13,0,1,0,0,0,0,0,0,0,1,9,60011,50,40,0,0,3,60029,0,0,24,16)
    H.note(1105,5,9,0,0,0,0,0,0,0,0,0,1,9,60015,50,40,0,0)
    local b=H.review()
    assert(#b.problems==H.problemCount())
    local p=b.problems[1]
    local description=(p.where.." "..p.saw):lower()
    assert(description:find("button caption") and description:find("bottom right"),description)
    assert(not description:find("600") and p.saw:find("24 high, room 16"))
    assert(not a.problems[1].saw:find("42"),"legacy control number displayed")
    local n=0
    for _,r in ipairs(b.rows) do
        if r.status:find("Shortened on purpose") then
            n=n+1
            assert(not r.action and r.title:find("Words and names"))
            assert(r.status:lower():find("label") and not r.status:find("600"))
            if r.title:find("13") then assert(r.status:find("top left")) end
        end
    end
    assert(n==2 and table.concat(b.counts," "):find("Shortened on purpose 2") and #b.counts<=12)
    H.note(1101,1,13,0,0,0,0,0,1,0,0,0,1,10,60068,0,0,0,0)
    p=H.review().problems[1]
    assert(p.where:lower():find("scroll bar") and p.where:find("bottom center") and p.saw:find("Nothing to scroll"))
    H.notes[1101],H.notes[1105]=old,nil
end
H.notes[16]=H.notes[7]
H.note(7,2,0,1,0,0,0,0,time()+300,8,0,0,3,0,0,H.version)
H.notes[1101],H.notes[1502],H.notes[1104],H.notes[5]=nil,nil,nil,nil
local prior=H.review()
assert(H.problemCount()==1 and #prior.problems==1)
assert(prior.problems[1].saw:find("Warnings 1") and prior.problems[1].retest:find("warnings 0"))
assert(prior.problems[1].saw:find("Measurement errors 2"))
H.note(16,24,0,0,0,4,0,0,time(),24,0,1,28,0,0,H.version)
local saved=H.review().problems[1]
assert(saved.title=="Earlier scan" and saved.saw:find("Measurement errors 4") and saved.retest:find("measurement errors 0"))
H.notes={}
H.retry(238)
H.mark(238,1,1)
assert(H.step(30,1,1,1,51))
assert(not find(H.review().rows,30).done)
assert(H.step(30,2,2,2,1))
local b=H.review()
local horn=find(b.problems,30)
assert(horn.said=="Problem" and horn.saw=="Sample played")
assert(find(b.problems,238).retest:find("worked"))
H.retry(30)
assert(H.step(30,1,1,1,51))
assert(find(H.review().problems,30).retest:find("not tested yet"))
assert(H.step(30,2,2,1,0))
local old=find(H.review().problems,30)
assert(old.retest:find("worked") and old.said==horn.said)
assert(H.problemCount()==2)
-- Other checks puts the tester's next decisions first, even after deferral.
assert(H.step(31,2,2,3,8))
assert(H.step(122,2,2,3,7))
assert(H.step(215,1,1,1,2))
assert(H.step(503,1,1,1,2))
local function checkOrder(rows)
    local seen,last,name={},0,""
    for _,r in ipairs(rows) do
        local rank=r.status:find("^Your turn") and 1 or r.done and 3 or r.status:match("^Not tested: ") and 4 or 2
        local key=r.title:lower()
        assert(rank>last or rank==last and key>=name,"Other checks out of order at "..r.title.." / "..r.status)
        seen[rank],last,name=true,rank,key
    end
    for rank=1,4 do assert(seen[rank],"Missing row group "..rank) end
end
checkOrder(H.review().rows)
print("My results passed visibility, scan details, diagnostics, unanswered steps and retests")
