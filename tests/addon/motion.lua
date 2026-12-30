-- Model the client restoring child alpha when an opening animation ends.
-- Exercise both motion targets and every accessible screen, with and without pacing.
local h=assert(io.open("tests/addon/panel.lua","rb"))
local src=h:read("*a"):gsub("\r\n","\n")
h:close()
src=src:sub(1,assert(src:find("local vigil, morth, rumor = newClient",1,true))-1)
src=src:gsub("local methods = {}",[[local methods = {}
        function methods:SetAlpha(a) self.alphaValue=a end
        function methods:GetAlpha() return self.alphaValue or 1 end
        function methods:SetColorTexture(r,g,b,a) self.solid={r,g,b,a} end
]],1)
-- Preserve vertex opacity separately. Alternating table stripes are a white
-- pixel at 3.5 percent tint, not an opaque square when UI alpha returns to 1.
src=src:gsub("function methods:SetVertexColor%(r, g, b%)", "function methods:SetVertexColor(r, g, b, a) self.tintAlpha=a or 1;")
local newClient=assert(loadstring(src.."\nreturn newClient"))()
-- A press can re-show client-owned artwork without playing a fade.
do
    local c=newClient("Rumor")
    local g,e=c.ns.panel,c.env
    local parts={}
    local function button(name)
        local b=e.CreateFrame("Button",nil,e.UIParent)
        for _,state in ipairs({"Normal","Pushed","Highlight","Disabled"}) do
            local t=b:CreateTexture(nil,"ARTWORK")
            b["Get"..state.."Texture"]=function() return t end
            parts[name.." "..state]=t
        end
        return b
    end
    local b=button("button")
    b.Left=b:CreateTexture(nil,"BACKGROUND")
    g.skin(b)
    g.lookClose(button("close"))
    parts.thumb=g.stSlider(e.UIParent,{from=0,to=1,step=.1,show=tostring}).thumb
    local exposed={}
    for name,t in pairs(parts) do
        assert(not t:IsShown(),name.." must stay hidden through a fade")
        t:Show()
        if t:GetAlpha()~=0 then exposed[#exposed+1]=name end
    end
    assert(#exposed==0,"Client exposed "..table.concat(exposed,", "))
end
local function check(paced,knight)
    local c=newClient(knight and "Morth" or "Rumor")
    local n,e=c.ns,c.env
    local g,p=n.panel,n.panelEnv
    local ui=p.db.ui
    for _,f in ipairs(n.FEATURES) do
        local k=f.key
        n.setFeature(ui,k,k~="stream" and k~="streamer" and k~="merges" and k~="starter")
    end
    ui.tourDone,ui.tourOffered=true,true
    if paced then
        e.GetTime=e.time
        g.startPacing()
    end
    assert((g.driver~=nil)==paced)
    local function settle()
        local i=0
        while g.jobs and #g.jobs>0 do
            g.workStep(g.driver,1/60)
            i=i+1
            assert(i<3000)
        end
        assert(not next(g.netBad or {}))
    end
    local function white(t)
        if t.kind~="Texture" or not t:IsVisible() or t:GetAlpha()==0 then return false end
        local col=t.solid or t.color
        local flat=t.solid or (type(t.texturePath)=="string" and t.texturePath:upper():find("WHITE8X8",1,true))
        return flat and (not col or col[1]==1 and col[2]==1 and col[3]==1 and (col[4] or t.tintAlpha or 1)==1)
    end
    local function reset()
        for _,w in ipairs(e.frames) do w:SetAlpha(1) end
    end
    local frame=e.UDLBlackLedgerFrame
    ui.skinMotion=false
    g.nav={tab="home"}
    g.openWindow()
    settle()
    assert(not g.lookNow().motion)
    frame:Hide()
    ui.skinMotion=true
    g.openWindow()
    settle()
    assert(g.lookNow().motion)
    g.spShow({{kind="title",text="Test title"},{kind="line",text="Test line"}})
    reset()
    p.refresh()
    g.spShow(g.spFrame.lines,true)
    settle()
    for key,b in pairs(g.tabButtons) do
        if b:IsVisible() then
            assert(not white(b.background) and not white(b.border),"white tab after fade: "..key)
        end
    end
    local pages={}
    for k in pairs(p.views) do if (k=="examine")==knight then pages[#pages+1]=k end end
    table.sort(pages)
    for _,k in ipairs(pages) do
        ui.skinMotion=false
        g.openView(k)
        settle()
        assert(g.nav.view==k,k)
        local hidden={}
        for _,w in ipairs(e.frames) do
            if w:GetAlpha()==0 and w:IsVisible() then hidden[w]=true end
        end
        ui.skinMotion=true
        p.refresh()
        settle()
        reset()
        p.refresh()
        g.drawTrackers()
        settle()
        for _,w in ipairs(e.frames) do
            assert(not white(w),k.." white texture "..tostring(w.texturePath))
            if hidden[w] and w:IsVisible() then assert(w:GetAlpha()==0,k.." exposed "..w.kind) end
        end
    end
    return #pages
end
for _,paced in ipairs({false,true}) do
    local total=check(paced,false)+check(paced,true)
    assert(total==72)
    print("Motion checks",total,"screens, paced",paced)
end
