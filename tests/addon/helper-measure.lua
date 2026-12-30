PAGESWAIT=true
-- A synthetic panel. No player's book, settings or report is loaded.
local h=assert(io.open("tests/addon/panel.lua","rb"))
local src=h:read("*a"):gsub("\r\n","\n")
h:close()
src=src:sub(1,assert(src:find("local vigil, morth, rumor = newClient",1,true))-1)
local c=assert(loadstring(src.."return newClient('Rumor')"))()
local n,e=c.ns,c.env
local g,p=n.panel,n.panelEnv
local ui=p.db.ui
for _,f in ipairs(n.FEATURES) do
    local k=f.key
    n.setFeature(ui,k,k~="stream" and k~="streamer" and k~="merges" and k~="starter")
end
ui.tourDone,ui.tourOffered=true,true
e.geometry=true
e.GetTime=e.time
g.startPacing()
g.nav={tab="home"}
g.openWindow()
local function settle()
    local steps=0
    while g.jobs and #g.jobs>0 do
        g.workStep(g.driver,1/60)
        steps=steps+1
        assert(steps<=3000)
    end
end
settle()
local index={}
for i=1,g.helperRead("count") do index[g.helperRead("key",i)]=i end

local function constant(value) return function() return value end end
local function numeric(t)
    for _,v in pairs(t) do
        if type(v)=="table" then numeric(v)
        elseif type(v)=="string" then assert(not v:find("Private",1,true),"raw text in measurement") end
    end
end

-- Simulate a client returning its own file ID for WHITE8X8. There is no
-- color getter. A frame can clip its children without being a scroll frame.
do
    local sample=e.CreateFrame("Frame",nil,e.UIParent)
    sample:SetSize(600,300)
    sample:SetPoint("CENTER",e.UIParent,"CENTER")
    local clip=e.CreateFrame("Frame",nil,sample)
    clip:SetPoint("TOPLEFT",sample,"TOPLEFT")
    clip:SetSize(120,40)
    clip.DoesClipChildren=constant(true)
    clip.GetClipsChildren=nil
    local caption=clip:CreateFontString(nil,"ARTWORK")
    caption:SetSize(100,20)
    caption:SetPoint("TOPLEFT",clip,"TOPLEFT",0,-90)
    caption:SetText("Private outside")
    caption.IsTruncated=constant(true)
    local flat=sample:CreateTexture(nil,"OVERLAY")
    sample.regs={flat}
    flat:SetSize(90,22)
    flat:SetPoint("CENTER",sample,"CENTER")
    flat.GetVertexColor=function() return 1,1,1,1 end
    flat.GetColorTexture=nil
    local create,probe,calls=e.UIParent.CreateTexture,nil,0
    e.UIParent.CreateTexture=function(self,...)
        probe=create(self,...)
        probe.GetTexture=function(t)
            if t.texturePath=="Interface\\Buttons\\WHITE8X8" then return 917253 end
        end
        calls=calls+1
        return probe
    end
    local function inspect(id)
        flat.GetTexture=constant(id)
        return n.helperMeasure(sample,sample,{},ui,true)
    end
    local seen=inspect(917253)
    local other=inspect(130937)
    local unknown=inspect(130871)
    clip.DoesClipChildren=constant(false)
    local exposed=inspect(917253)
    e.UIParent.CreateTexture=create
    local failed={}
    local function expect(ok,msg) if not ok then failed[#failed+1]=msg end end
    expect(seen.white==1 and exposed.white==1 and seen.unread==0,"client white file ID")
    expect(other.white==0 and unknown.white==0,"guessed file ID")
    expect(calls==1 and probe and not probe:IsShown(),"one hidden reference")
    expect(seen.clip==0 and exposed.clip==1,"DoesClipChildren")
    assert(#failed==0,table.concat(failed," / "))
end

-- Native button captions appear in GetRegions too. Measure a cut caption
-- once, and keep a deliberately shortened label distinct from a failure.
do
    local sample=e.CreateFrame("Frame",nil,e.UIParent)
    sample:SetSize(600,300)
    sample:SetPoint("CENTER",e.UIParent,"CENTER")
    local function inspect()
        local result=n.helperMeasure(sample,sample,{},ui,true)
        numeric(result)
        assert(result.unread==0)
        return result
    end
    local b=e.CreateFrame("Button",nil,sample,"UIPanelButtonTemplate")
    b:SetPoint("TOPLEFT",sample,"TOPLEFT",8,-8)
    b:SetSize(120,25)
    b:SetText("Private caption")
    local caption=b:GetFontString()
    caption:SetSize(100,20)
    caption.IsTruncated=constant(true)
    local own=inspect()
    assert(own.clip==1 and own.measured==1 and #own.details==1)
    local loose=sample:CreateFontString(nil,"ARTWORK")
    loose:SetText("Private long label")
    loose:SetSize(80,20)
    loose:SetPoint("BOTTOMRIGHT",sample,"BOTTOMRIGHT",-8,8)
    loose.IsTruncated=constant(true)
    loose.udlFullOnHover=b
    assert(inspect().clip==2,"a marker alone is not a hover")
    b:SetScript("OnEnter",function() error("the scan must never open a tooltip") end)
    local both=inspect()
    local bar=e.CreateFrame("ScrollFrame",nil,sample)
    bar:SetSize(100,120)
    bar:SetPoint("CENTER",sample,"CENTER")
    bar.ScrollBar=e.CreateFrame("Frame",nil,bar)
    bar.ScrollBar:SetSize(12,120)
    bar.ScrollBar:SetPoint("RIGHT",bar,"RIGHT")
    bar.GetVerticalScrollRange=constant(0)
    local stuck=inspect()
    bar.ScrollBar:Hide()
    assert(inspect().scroll==0,"hidden native bar")
    bar.ScrollBar:Show()
    bar.GetVerticalScrollRange=constant(30)
    assert(inspect().scroll==0,"needed native bar")
    local failed={}
    local function expect(value,what) if not value then failed[#failed+1]=what end end
    expect(own.details[1][2]==60021,"top left button caption")
    expect(both.clip==1 and both.shortened==1 and both.details[1][1]==1 and both.details[2][1]==9
        and both.details[2][2]==60019,"bottom right label shortened on purpose, after issues")
    expect(stuck.scroll==1 and stuck.details[2][1]==10 and stuck.details[2][2]==60065,"unused center scroll bar")
    assert(#failed==0,table.concat(failed," / "))
    b:Hide()
    local noHover=inspect()
    assert(noHover.shortened==0 and noHover.clip==1,"hidden hover target")
    b:Show()

    -- A list in the side panel is outside the page. Some templates expose
    -- the bar only by its global name, with no ScrollBar member.
    local shell=e.CreateFrame("Frame",nil,e.UIParent)
    shell:SetSize(700,400)
    local side=e.CreateFrame("ScrollFrame","PrivateSide",shell)
    side:SetSize(120,120)
    side:SetPoint("TOPLEFT",sample,"TOPLEFT")
    side.GetVerticalScrollRange=constant(0)
    local arrows=e.CreateFrame("Frame","PrivateSideScrollBar",side)
    arrows:SetSize(12,120)
    arrows:SetPoint("TOPLEFT",side,"TOPLEFT")
    local extra=n.helperMeasure(sample,shell,{},ui,true)
    assert(extra.scroll==1 and extra.details[2][2]==60061,"named side scrollbar")
    arrows:Hide()
    assert(n.helperMeasure(sample,shell,{},ui,true).scroll==0,"hidden side scrollbar")

    for i=1,34 do
        local text=sample:CreateFontString(nil,"ARTWORK")
        text:SetPoint("BOTTOMLEFT",sample,"BOTTOMLEFT")
        text:SetSize(80,20)
        text:SetText("Private label")
        text.IsTruncated=constant(true)
        text.udlFullOnHover=b
    end
    local many=inspect()
    assert(many.shortened==35 and many.clip==1 and #many.details==32)
    assert(many.details[1][1]==1 and many.details[32][1]==9,"short labels displaced a warning")
end

-- The old -2 for Claimed Grounds could mean several different things.
-- Reproduce each separately. Do not infer which one happened to a tester.
local function grounds()
    local nav,prior,oldOrder=g.nav,g.drawFaults,ui.order
    local key,fit,_,_,m=g.helperRead("screen",index.grounds,13)
    assert(key=="grounds" and g.nav==nav and g.drawFaults==prior and not g.measuring)
    assert(ui.textSize==13 and ui.order==oldOrder and p.db.ui==ui)
    numeric(m)
    return fit,m
end
ui.textSize=13
local refresh,fitProblems=g.refreshGrounds,g.fitProblems
for _,size in ipairs({12,13,15,22}) do
    local key,fit=g.helperRead("screen",index.grounds,size)
    assert(key=="grounds" and fit>=0 and ui.textSize==13)
end
g.refreshGrounds=function() error("Private synthetic failure") end
local fit,detail=grounds()
assert(fit==-2 and detail.fault==index.grounds,"drawing error")
g.refreshGrounds=function() g.nav.view="words" end
assert(grounds()==-3,"redirect")
g.refreshGrounds=refresh
g.fitProblems=function() return nil end
assert(grounds()==-4,"no geometry")
g.fitProblems=function() error("Private geometry") end
assert(grounds()==-5,"protected geometry")
g.fitProblems=fitProblems
assert(grounds()>=0,"a previous error leaked into a good reading")
local _,unavailable,_,_,why=g.helperRead("screen",index.examine,13)
assert(unavailable==-1 and why.why>=1 and why.why<=4 and not p.cards.examine:IsShown())

-- Work on the real glossary scroll area with controlled label metrics.
-- Probe every page after the opening fade and use the current font size.
-- The account's menu order and Motion choice must survive every probe.
for _,motion in ipairs({false,true}) do
    ui.skinMotion=motion
    local order=motion and {guild={"news","daily"}} or {}
    ui.order=order
    local frame=e.UDLBlackLedgerFrame
    local opening=frame.lookMotion
    if motion then
        frame.lookMotion={IsPlaying=constant(true)}
        assert(grounds()==-6,"a scan ran before the fade finished")
        frame.lookMotion=opening
    end
    local seen,skipped=0,0
    for i=1,g.helperRead("count") do
        local key,fit,clip,_,m=g.helperRead("screen",i,13)
        assert(m.order==(motion and 1 or 0))
        assert(ui.skinMotion==motion and ui.order==order and ui.textSize==13)
        assert(not motion or order.guild[1]=="news")
        if fit==-1 then
            assert(m.why>=1 and m.why<=4 and not p.cards[key]:IsShown())
            skipped=skipped+1
        else
            assert(m.motion==(motion and 1 or 0),key)
            assert(fit>=0,key.." "..tostring(fit))
            assert(clip==0 and m.white==0 and m.wide==0 and m.tip==0 and m.scroll==0,key)
            seen=seen+1
        end
    end
    assert(skipped==17 and seen==56,"synthetic officer's available pages")
end

g.openView("words")
settle()
local words,viewport=p.views.words,e.UDLBlackLedgerWordsScroll
local page=viewport:GetChildren()
assert(words:IsVisible() and page:IsVisible())
page:SetPoint("TOPLEFT",viewport,"TOPLEFT",0,0)
viewport.GetScrollChild=constant(page)
viewport.GetVerticalScrollRange=constant(600)
viewport.GetVerticalScroll=constant(0)
local function label(y,cut)
    local t=page:CreateFontString(nil,"ARTWORK")
    t:SetText("Private glossary example that wraps onto two lines")
    t:SetPoint("TOPLEFT",page,"TOPLEFT",4,-y)
    t:SetSize(156,32)
    t.GetStringWidth=constant(305)
    t.GetStringHeight=constant(28)
    t.CanWordWrap=constant(true)
    t.GetNumLines=constant(2)
    t.IsTruncated=constant(cut)
    return t
end
local wrapped=label(10,false)
label(viewport:GetHeight()+80,true)
local hidden=label(80,true)
hidden:Hide()
local function measure()
    local result=n.helperMeasure(words,e.UDLBlackLedgerFrame,g,ui)
    numeric(result)
    return result
end
assert(measure().clip==0,"wrapped, hidden or offscreen words counted as clipped")
wrapped.IsTruncated=constant(true)
wrapped.GetStringHeight=constant(80)
local broken=measure()
assert(broken.clip==1,"one clipped label should have one reason")
local reasons=0
for _,d in ipairs(broken.details) do
    if d[1]==1 then
        assert(type(d[2])=="number" and d[3]>d[4] and d[5]>d[6])
        reasons=reasons+1
    end
end
assert(reasons==1)
wrapped.IsTruncated=false
assert(measure().clip==1,"a clipped label still needs a reason on older clients")
wrapped.IsTruncated=function() error("Private hidden value") end
local blocked=measure()
assert(blocked.unread>0 and blocked.clip==0,"an unreadable label is not a problem")
wrapped.GetStringHeight=constant(28)
wrapped.IsTruncated=constant(false)

-- The mock panel normally omits textures from GetRegions. Add a real
-- visible rectangle over the glossary to simulate a client fade artifact.
local flat=page:CreateTexture(nil,"OVERLAY")
page.regs[#page.regs+1]=flat
flat:SetPoint("TOPLEFT",page,"TOPLEFT",4,-10)
flat:SetSize(80,28)
flat.GetTexture=constant("Interface\\Buttons\\WHITE8X8")
flat.GetAlpha=constant(1)
local function white() return 1,1,1,1 end
flat.GetVertexColor=white
local tracker=e.CreateFrame("Frame",nil,e.UIParent)
tracker.lines={wrapped}
local originalTip=g.trackerTipLines
local originalTrackers=g.trackerFrames
g.trackerFrames={whispers=tracker}
g.trackerTipLines=function(f)
    assert(f==tracker)
    return {wrapped:GetText()}
end
local width=page:GetWidth()
local card=e.CreateFrame("Frame",nil,page)
card:SetWidth(width)
page.lookCards={{at=card}}

for _,motion in ipairs({false,true}) do
    ui.skinMotion=motion
    local order=motion and {guild={"news","daily"}} or {}
    ui.order=order
    flat.GetEffectiveAlpha=constant(1)
    page:SetWidth(viewport:GetWidth()+26)
    viewport.GetVerticalScroll=constant(300)
    local m=measure()
    assert(m.motion==(motion and 1 or 0) and m.order==(motion and 1 or 0))
    assert(ui.skinMotion==motion and ui.order==order and (not motion or order.guild[1]=="news"))
    assert(m.white==1 and m.wide>=1 and m.scroll==1 and m.tip==1,"missing visual defect")
    assert(n.helperMeasure(words,e.UDLBlackLedgerFrame,g,ui,true).scroll==0,"same page refresh")
    flat.GetEffectiveAlpha=constant(.03)
    viewport.GetVerticalScroll=constant(0)
    page:SetWidth(width)
    wrapped.IsTruncated=constant(true)
    local good=measure()
    assert(good.white==0 and good.wide==0 and good.scroll==0 and good.tip==0)
    wrapped.IsTruncated=false
    wrapped.GetMaxLines=constant(2)
    local capped=measure()
    assert(capped.clip==1 and capped.tip==0,"cut at the last line")
    wrapped.GetMaxLines=constant(3)
    local visible=measure()
    assert(visible.clip==0 and visible.tip==1,"wrapped within the line limit")
    wrapped.IsTruncated=constant(false)
    card:SetWidth(width+26)
    assert(measure().wide==1,"a card overflowed its page")
    card:SetWidth(width)
    assert(measure().scroll==0)
    flat.GetEffectiveAlpha=constant(1)
    flat.GetVertexColor=function() return 1,1,1,.035 end
    assert(measure().white==0,"nearly clear stripe")
    flat.GetVertexColor=function() return .45,.1,.1,1 end
    assert(measure().white==0,"tinted texture")
    flat.GetVertexColor=white
    flat:Hide()
    assert(measure().white==0,"hidden texture")
    flat:Show()
end
g.trackerFrames,g.trackerTipLines=originalTrackers,originalTip
print("Claimed Grounds, Words and names, and visual measurements passed with Motion on and off")
