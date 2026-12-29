-- Job 19 panel comparison, Lua 5.1. Use the same copy of this file from both repository roots.
-- Make a different empty output directory for each revision. Capture each combination with:
-- lua5.1 visual.lua capture DIR recruit 12 cards
-- Ranks: recruit, initiate, squire, knight, officer, "arch lich". Sizes: 12, 15, 22. Looks: cards, plain.
-- Compare every combination or append one case name, such as recruit-12-cards:
-- lua5.1 visual.lua compare BASE_DIR CANDIDATE_DIR
-- A positive count is an addition to the candidate and a negative count is a removal.
-- A header records the requested page and actual tab and view. Some ranks redirect to Home.
-- The mock reports shown panel descendants, including scroll content outside the viewport.
-- A '?' marks unresolved coordinates followed by stored width and height. Paint order is not compared.
local mode,first,second,third,fourth = ...
if mode=="compare" then
    local base,candidate,only=assert(first),assert(second),third
    local total,failed,files=0,0,0
    local function readPage(file)
        local line=file:read("*l")
        if not line then return end
        local name,n=line:match("^@ (.+) (%d+)$")
        assert(name,line)
        local rows={}
        for i=1,tonumber(n) do
            local row=assert(file:read("*l"),"incomplete "..line)
            assert(not row:match("^@ "),line)
            -- The mock's text field is sometimes reused for a label widget. Its address varies by process.
            rows[i]=row:gsub("|table: %x+|","|<widget>|")
        end
        return name,rows
    end
    local function compare(tag)
        local left=assert(io.open(base.."/"..tag..".txt","rb"))
        local right=assert(io.open(candidate.."/"..tag..".txt","rb"))
        local cases=0
        while true do
            local a,x=readPage(left)
            local b,y=readPage(right)
            if not (a or b) then break end
            cases=cases+1
            total=total+1
            local delta={}
            for _,s in ipairs(x or {}) do delta[s]=(delta[s] or 0)-1 end
            for _,s in ipairs(y or {}) do delta[s]=(delta[s] or 0)+1 end
            local mismatch={}
            for s,n in pairs(delta) do
                if n~=0 then mismatch[#mismatch+1]=("%+d %s"):format(n,s) end
            end
            if a~=b or #mismatch>0 then
                failed=failed+1
                print("DIFF",a,b,#mismatch)
                table.sort(mismatch)
                for _,line in ipairs(mismatch) do print(line) end
            end
        end
        assert(cases>0 and cases%2==0, "incomplete case "..tag)
        files=files+1
        left:close()
        right:close()
        print("COMPARED",tag,cases)
    end
    if only then compare(only)
    else
        for _,rank in ipairs({"recruit","initiate","squire","knight","officer","arch-lich"}) do
            for _,size in ipairs({12,15,22}) do
                for _,look in ipairs({"cards","plain"}) do compare(rank.."-"..size.."-"..look) end
            end
        end
    end
    print("TOTAL",files,"cases",total,"pages",failed,"different")
    os.exit(failed==0 and 0 or 1)
end
assert(mode=="capture","use capture or compare")
local out,rank,size,look=assert(first),assert(second),assert(third),assert(fourth)
assert(size=="12" or size=="15" or size=="22")
assert(look=="cards" or look=="plain")
-- The calendar calls date without a timestamp to display local time. Pin that input in the mock.
local wall=os.date
local fixed=os.time({year=2026,month=12,day=29,hour=11,min=0,sec=0})
os.date=function(fmt,stamp) return wall(fmt,stamp or fixed) end
math.randomseed(19)
local function vec(t)
    if not t then return "" end
    local a = {}
    for i,v in ipairs(t) do a[i] = type(v) == "table" and (rawget(v,"name") or vec(v)) or tostring(v) end
    return table.concat(a,",")
end
local function snapshot(env)
    RCACHE = {}
    local rows = {}
    local seen = {[env.UDLBlackLedgerFrame]=true}
    local function shown(w)
        if not w or w.shown == false then return false end
        if seen[w] == nil then
            seen[w]=false
            seen[w]=shown(rawget(w,"parentFrame") or rawget(w,"parent") or rawget(w,"scrollIn"))
        end
        return seen[w]
    end
    for _,w in ipairs(env.frames) do
        if shown(w) then
            local l = w:GetLeft()
            local geom = l and vec({l,w:GetTop(),w:GetRight(),w:GetBottom()}) or vec({"?",w.width,w.height})
            local f = rawget(w,"udlWords") or w
            local t = {type(w.kind)=="string" and w.kind or type(w.kind),geom,tostring(w.text):gsub("\n","\\n"),vec(FONTOF(f)),vec(TEXTCOLOR(f)),vec(w.color),w.texturePath or "",w.layer or "",type(w.sub)=="table" and "<widget>" or w.sub or "",tostring(w.checked),tostring(rawget(w,"enabled"))}
            for _,k in ipairs({"Alpha","ColorTexture","TexCoord","JustifyH","JustifyV","DrawLayer","FrameLevel","FrameStrata","Scale","Spacing","WordWrap","MaxLines","TextInsets","BlendMode","NormalFontObject"}) do
                local v=rawget(w,"kSet"..k)
                if v then t[#t+1]=k.."="..vec(v) end
            end
            rows[#rows+1]=table.concat(t,"|")
        end
    end
    RCACHE=nil
    assert(#rows>20,"empty panel")
    table.sort(rows)
    return rows
end
function AFTER(c,G,ns,pe,env)
    env.GetGuildInfo=function(unit) if unit=="player" then return "Undead Lords" end end
    env.IsInGuild=function() return true end
    env.game.inInstance,env.game.kind=false,nil
    if G.practiceShown and not G.practiceShown() then G.practiceSwitch() end
    local bl=env.SlashCmdList.UDLBLACKLEDGER
    bl("practice reset")
    bl("practice "..rank)
    assert(G.practice.as.rankName:lower()==rank)
    local ui=pe.db.ui
    for _,f in ipairs(ns.FEATURES) do
        if f.key~="stream" and f.key~="streamer" then ns.setFeature(ui,f.key,true) end
    end
    ns.setFeature(ui,"starter",false)
    ui.tourOffered,ui.tourDone,G.tour=true,true,nil
    G.tourDraw()
    G.trackerUi().trackersOff=true
    ui.skinCards,ui.textSize=look=="cards",tonumber(size)
    G.layout()
    pe.refresh()
    assert(G.lookNow().cards==ui.skinCards)
    local pages,keys={},{}
    for _,tab in ipairs(G.TABS) do
        if G.tabButtons[tab.key].shown then pages[#pages+1]={"tab-"..tab.key,G.openTab,tab.key} end
    end
    for key in pairs(pe.views) do if type(key)=="string" and key~="settings" then keys[#keys+1]=key end end
    table.sort(keys)
    for _,k in ipairs(keys) do pages[#pages+1]={k,G.openView,k} end
    pages[#pages+1]={"settings",G.openView,"settings"}
    for i,g in ipairs(ns.MODERN_SETTINGS) do
        for j in ipairs(g.pills or {1}) do
            pages[#pages+1]={"settings-"..i.."-"..j,function()
                if G.nav.view~="settings" then G.openView("settings") end
                G.stGo(i,j)
                G.refreshSettings()
            end}
        end
    end
    -- The panel mock's SetShown does not fire child OnShow hooks when
    -- their parent becomes visible. Deliver those button events on both builds.
    local visible = {}
    local function buttonShows()
        for _,b in ipairs(G.skinned or {}) do
            local now = b:IsVisible()
            if now and not visible[b] and b.scripts.OnShow then b.scripts.OnShow(b) end
            visible[b] = now
        end
    end
    local tag=rank:gsub(" ","-").."-"..size.."-"..look
    local file=assert(io.open(out.."/"..tag..".txt","wb"))
    assert(#pages>80,"missing pages")
    for _,direction in ipairs({"forward","reverse"}) do
        for i=1,#pages do
            local p=pages[direction=="forward" and i or #pages+1-i]
            p[2](p[3])
            assert(not G.lookFailed)
            buttonShows()
            local rows=snapshot(env)
            local label=table.concat({tag,direction,p[1],G.nav.tab or "-",G.nav.view or "-",#rows}," ")
            file:write("@ ",label,"\n",table.concat(rows,"\n"),"\n")
            print(label)
        end
    end
    assert(file:close())
    os.exit(0)
end
assert(loadfile("tests/addon/draw.lua"))("Rumor",nil,"","tests/addon/widths.lua","")
