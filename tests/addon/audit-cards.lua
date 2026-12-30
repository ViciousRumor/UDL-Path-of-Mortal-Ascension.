-- Run from the repository root with lua5.1 tests/addon/audit-cards.lua.
-- A single simulated client and made-up messages only.
local file = assert(io.open("tests/addon/panel.lua"))
local src=file:read("*a");file:close()
local build=assert(loadstring(src:sub(1,assert(src:find("local vigil, morth, rumor = newClient",1,true))-1).."return newClient"))
local c=build()("Rumor")
local G,pe,ns,env=c.ns.panel,c.ns.panelEnv,c.ns,c.env
local now=G.serverNow()
local db=pe.db
local roster={Morth={rank="Knight"}, Rumor={rank="Inner Council"}}
local function put(d,who,when,holder,claim,st)
  local x={by=who,name="Krag",status=st or "New",recruiter=holder,claimed=claim and now+claim or 0,added=now-1,changed=now+when}
  return ns.receiveInterested(d,ns.decode(ns.buildInterested(x)),who,"Rumor",roster,now+6)
end

for _,order in ipairs({"123","132","213","231","312","321"}) do
    local d={}
    for token in order:gmatch(".") do
        if token=="1" then put(d,"Morth",1,"Morth",1)
        elseif token=="2" then put(d,"Morth",2,"",nil)
        else put(d,"Rumor",3,"Rumor",3) end
    end
    local function holder() return ns.talkHolder(d.talk.people.krag,now+6) end
    assert(holder()=="Rumor","F-21-037 order "..order)
    assert(not put(d,"Morth",1,"Morth",1) and holder()=="Rumor","stale claim")
    assert(not put(d,"Rumor",3,"Rumor",3) and #ns.talkList(d)==1,"duplicate")
end
for _,reverse in ipairs({false,true}) do
    local d={}
    if reverse then put(d,"Rumor",2,"Rumor",2) end
    put(d,"Morth",1,"Morth",1)
    if not reverse then put(d,"Rumor",2,"Rumor",2) end
    assert(d.talk.people.krag.recruiter=="Morth","first active claim wins")
    assert(not ns.buildInterested(d.talk.people.krag):find("contenders"),"wire")
    assert(put(d,"Rumor",3,"Rumor",2,"Do not contact"))
    assert(not put(d,"Morth",4,"Morth",1,"Talking"))
    assert(not put(d,"Rumor",5,"Rumor",2,"Joined"))
    assert(d.talk.people.krag.status=="Do not contact","F-21-037 opt-out")
end
do
    local d={}
    put(d,"Morth",1,"Morth",1)
    put(d,"Rumor",2,"Rumor",2)
    put(d,"Morth",3,"",nil)
    assert(not ns.talkHolder(d.talk.people.krag,now+6),"older blocked claim not revived")
end
print("F-21-037 passed all six orders, claim, release, replay and opt-out checks")
ns.setFeature(db.ui,"recruittalk",true)
ns.adBook(db).last=now
G.inCombat=true
G.onStrangerWhisper("Azure",nil)
G.onStrangerWhisper("Violet",nil)
G.onStrangerWhisper("Azure",nil)
assert(not G.askNow and G.talkWait)
G.inCombat=nil
G.talkTry()
assert(G.askNow and G.askNow.title=="Add Azure to Interested?")
G.talkTry()
assert(G.askNow.title=="Add Azure to Interested?","on-screen prompt overwritten")
G.askNow.buttons[2][2]()
G.talkTick()
assert(G.askNow and G.askNow.title=="Add Violet to Interested?")
G.askNow.buttons[1][2]()
G.talkTry()
assert(G.talkGet("Violet") and not G.talkGet("Azure") and not G.askNow and not G.talkWait)
G.inCombat=true
G.onStrangerWhisper("Beryl",nil)
G.onStrangerWhisper("Silver",nil)
G.talkWait[1].at=G.talkWait[1].at-121
G.inCombat=nil
G.talkTry()
assert(G.askNow and G.askNow.title=="Add Beryl to Interested?","long combat lost caller")
G.askNow.buttons[2][2]()
G.talkTry()
assert(G.askNow.title=="Add Silver to Interested?")
G.askNow.buttons[2][2]()
G.askNow={title="Busy"}
G.onStrangerWhisper("Coral",nil)
G.talkWait[1].at=G.talkWait[1].at-121
G.askNow=nil
G.talkTry()
assert(not G.talkWait and not G.askNow,"out of combat expiry lost")
assert(not G.talkWait and not G.askNow)
print("F-21-038 passed combat replies, duplicate caller, expiry and dismissal")
G.recruitTab="interested"
G.openView("recruitment")
G.talkAdd("Amber","by hand")
G.talkDo("take")
pe.refresh()
local buttons={}
for _,btn in ipairs(G.talkPane.card.buttons) do if btn.what=="ask" then buttons[#buttons+1]=btn end end
local function click(i)
    local b=buttons[i]
    assert(b.enabled and b:IsVisible())
    b.scripts.OnClick(b)
end
local tick=10
env.GetTime=function() return tick end
local n=#env.chat
click(1)
click(1)
assert(#env.chat==n+1 and env.chat[n+1].kind=="WHISPER" and env.chat[n+1].text==ns.TALK_ASKS[1].text)
tick=tick+.6
click(1)
click(2)
assert(#env.chat==n+3 and env.chat[n+3].text==ns.TALK_ASKS[2].text,"follow-up blocked")
G.talkAdd("Beryl","by hand")
G.talkDo("take")
pe.refresh()
click(2)
assert(#env.chat==n+4,"different recipient blocked")
print("F-21-039 passed immediate double click, deliberate follow-up, distinct question and recipient")
