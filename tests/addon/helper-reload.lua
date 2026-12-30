-- A fresh client starts with just synthetic saved tables and the helper's
-- verified report. The player does not open the Ledger before PLAYER_LOGIN.
PAGESWAIT=true
local h=assert(io.open("tests/addon/panel.lua","rb"))
local src=h:read("*a"):gsub("\r\n","\n")
h:close()
src=src:sub(1,assert(src:find("local vigil, morth, rumor = newClient",1,true))-1)
src=src:gsub('    c.event%("ADDON_LOADED", "UDLBlackLedger"%)',[[
    if saved then
        env.UDLBlackLedgerCharDB=saved.book or env.UDLBlackLedgerCharDB
        env.UDLBlackLedgerAccountDB=saved.account
        env.UDLBlackLedgerTestDB=saved.report
    end
    env.C_AddOns.IsAddOnLoaded=function(name) return name=="UDLBlackLedgerTest" end
    env.UDLBlackLedgerTestReceiver=function(read) c.snapshot=read end
    c.event("ADDON_LOADED", "UDLBlackLedger")
]],1)
local factory=assert(loadstring("local saved=...\n"..src.."return newClient(saved and saved.alt and 'Morth' or 'Rumor')"))
local function client(saved)
    local c=factory(saved)
    local e,H=c.env,{}
    e.UISpecialFrames={}
    e.GetLocale=function() return "enUS" end
    e.GetScreenWidth=function() return 1920 end
    e.GetScreenHeight=function() return 1080 end
    e.UIParent.GetEffectiveScale=function() return 1 end
    e.InCombatLockdown=function() return false end
    e.IsInInstance=function() return false,"none" end
    for name in io.lines("addon/UDLBlackLedgerTest/UDLBlackLedgerTest.toc") do
        if name:match("%.lua$") then
            setfenv(assert(loadfile("addon/UDLBlackLedgerTest/"..name)),e)("UDLBlackLedgerTest",H)
        end
    end
    e.UDLBlackLedgerTestReceiver(assert(c.snapshot))
    local function event(name,...)
        H.boot.scripts.OnEvent(H.boot,name,...)
    end
    event("ADDON_LOADED","UDLBlackLedgerTest")
    event("PLAYER_LOGIN")
    local reloaded=saved~=nil and not saved.alt
    event("PLAYER_ENTERING_WORLD",not reloaded,reloaded)
    return c,H,event
end

local function before(open)
    local c,H,event=client()
    H.code="T1"
    local p,g,e=c.ns.panelEnv,c.ns.panel,c.env
    if open then
        c.ns.setFeature(p.db.ui,"merges",true)
        e.SlashCmdList.UDLBLACKLEDGER()
        g.openView("postnotice")
        g.postNoticeInput:udlSet("Synthetic draft")
        g.openView("memberrecord")
        assert(g.nav.view=="memberrecord" and g.nav.tab=="guild")
    end
    event("PLAYER_LOGOUT")
    c.event("PLAYER_LOGOUT")
    local report=assert(e.UDLBlackLedgerTestDB)
    assert(not report:find("Synthetic draft",1,true))
    local book=e.UDLBlackLedgerCharDB
    if open then
        assert(book.typed.UDLBlackLedgerNoticeInput=="Synthetic draft")
        assert(book.ui.view=="memberrecord")
        assert(H.notes[80]:match(",1,1$"),H.notes[80])
    end
    return {book=book,account=e.UDLBlackLedgerAccountDB,report=report}
end

local failures={}
local function expect(H,id,want,case)
    local got=H.verdict(id)
    if got~=want then failures[#failures+1]=case.." "..id.." got "..got..", expected "..want end
end
local c,H=client(before(true))
expect(H,1132,1,"saved Member Record at login")
expect(H,980,1,"restored notice at login")
assert(not c.ns.panel.nav)
c.env.SlashCmdList.UDLBLACKLEDGER()
assert(c.ns.panel.nav.view=="memberrecord" and c.ns.panel.nav.tab=="guild")
local lost=before(true)
lost.book.typed.UDLBlackLedgerNoticeInput=nil
lost.book.ui.view=nil
local _,after=client(lost)
expect(after,980,2,"lost draft")
expect(after,1132,2,"lost Member Record")
local _,empty=client(before(false))
expect(empty,980,3,"no prior draft")
expect(empty,1132,3,"no prior Member Record")
-- The report belongs to the account. Switching characters starts a new
-- login with a different book. Missing data on that character is not loss.
local other=before(true)
other.alt,other.book=true,nil
local _,alt,enter=client(other)
expect(alt,980,3,"character switch")
expect(alt,1132,3,"character switch")
enter("PLAYER_ENTERING_WORLD",false,true)
expect(alt,980,3,"late world event")
expect(alt,1132,3,"late world event")
assert(#failures==0,table.concat(failures,"\n"))
print("Reload checks preserve, detect loss, and leave absent opportunities open")
