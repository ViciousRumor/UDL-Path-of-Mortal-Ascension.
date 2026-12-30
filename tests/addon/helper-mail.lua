-- All debt, form and game data are local synthetic fixtures. No mail API.
local H={waitFor={}}
assert(loadfile("addon/UDLBlackLedgerTest/Guild.lua"))("Test",H)
local ns={sameName=function(a,b) return a==b end,bountyOwed=function() return true end,
    placedBountyGold=function(b) return b.gold end,featureOn=function() return false end}
assert(loadfile("addon/UDLBlackLedger/Pay.lua"))("Test",ns)
local f=assert(io.open("addon/UDLBlackLedger/PanelPvP.lua"))
local src=f:read("*a")
f:close()
local payment=src:sub(assert(src:find("function G.payPage()",1,true)),
    assert(src:find("-- The one record both ways of paying",1,true))-1)
local function test(two,mode)
    local G={can={},playFacts={},payAt=true,payOn=function() return true end,payDraw=function() end,
        alert=function() end,readable=function(x) return x~=nil and x~="Hidden" end}
    local db={ui={payTogether=two},bounties={}}
    local env=setmetatable({G=G,db=db,me="Tester",ns=ns,roster={Synthetic={}},frame={IsShown=function() end}},{__index=_G})
    env._G=env
    for i=1,two and 2 or 1 do
        db.bounties[i]={id=i,placer="Tester",target="Sample"..i,claim=1,claims={{hunter="Synthetic"}},gold=i}
    end
    for _,key in ipairs({"NameEditBox","SubjectEditBox","MoneyGold","MoneySilver","MoneyCopper"}) do
        env["SendMail"..key]={SetText=function(self,v)
            if key=="SubjectEditBox" and mode=="broken" then v="" end
            if key=="MoneyGold" and mode=="blockedRead" then v="Hidden" end
            self.text=v
        end,GetText=function(self) return self.text end}
    end
    env.SendMailSendMoneyButton={GetChecked=function() return true end}
    local gold=50000
    env.GetMoney=function() return gold end
    G.bountyPaid=function(b) if mode~="unpaid" or b.id~=1 then b.paid=true end end
    setfenv(assert(loadstring(payment)),env)()
    local votes={}
    function H.prove(id,...) votes[id]=table.concat({...},",") end
    function H.read() return G.playFacts end
    local debt=assert(G.payOwed()[1])
    G.payFill(debt)
    if mode=="edit" then env.SendMailMoneyGold.text="9" end
    G.payPress()
    H.guildEvent("ADDON_ACTION_BLOCKED",1,"Other","SendMail")
    H.guildEvent("ADDON_ACTION_BLOCKED",1,"UDLBlackLedger","Other")
    assert(not next(votes))
    if mode=="blocked" then H.guildEvent("ADDON_ACTION_BLOCKED",1,"UDLBlackLedger","SendMail()")
    elseif mode~="pending" then
        gold=gold-10000*debt.gold
        if mode=="zone" then G.playFacts={} end
        G.payDone()
    end
    H.guildProof({},G.playFacts)
    local k=two and 538 or 515
    if mode=="ok" then assert(votes[k]=="1,1,1" and votes[1049]=="1,1")
    elseif mode=="unpaid" then assert(votes[k]=="1,1,2" and votes[1049]=="1,1")
    elseif mode=="broken" then assert(votes[k]=="2,3,3" and not votes[1049])
    elseif mode=="blocked" then assert(votes[1049]=="1,2" and not votes[k])
    else assert(not next(votes),mode) end
    for _,v in pairs(G.playFacts) do assert(type(v)=="number") end
    votes={}
    H.guildProof(G.playFacts,G.playFacts)
    assert(not next(votes))
end
for _,mode in ipairs({"ok","unpaid","broken","blocked","blockedRead","edit","pending","zone"}) do
    test(false,mode)
    test(true,mode)
end
print("Single and combined synthetic payment observations passed")
