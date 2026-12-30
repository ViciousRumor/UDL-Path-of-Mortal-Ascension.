-- Use the same anchor geometry and font metrics as the screen fit checks.
local h=assert(io.open("tests/addon/draw.lua"))
local src=h:read("*a")
h:close()
src=src:sub(1,assert(src:find("if AFTER then",1,true))-1)
local G,ns,pe=assert(loadstring(src.."return G,ns,pe"))("Rumor",nil,"settings","tests/addon/widths.lua")
local short,long={},{}
local function visit(page)
    G.stAt=page
    G.settingsFit()
end
for i,group in ipairs(ns.MODERN_SETTINGS) do
    for j in ipairs(group.pills or {1}) do
        local page={group=i,pill=j}
        G.stAt=page
        G.refreshSettings()
        visit(page)
        local list=G.stWide and short or long
        list[#list+1]=page
    end
end
local changes,bad,counts,wraps=0,0,0,0
local function switch(page)
    visit(page)
    changes=changes+1
    if math.abs(G.settingsScroll:GetWidth()-6-G.settingsContent:GetWidth())>.01 then bad=bad+1 end
end
for _,a in ipairs(short) do
    for _,b in ipairs(long) do
        visit(a)
        switch(b)
        switch(a)
    end
end
for size=9,22 do
    pe.db.ui.textSize=size
    G.layout()
    for _,list in ipairs({short,long}) do
        for _,page in ipairs(list) do
            visit(page)
            for _,s in ipairs(G.stVisible) do
                if s.countedShort then
                    counts=counts+1
                    local room=math.min(s.label:GetWidth(),s.host:GetWidth()-11)
                    for _,p in ipairs(G.settingShown(s.row) or {}) do
                        local _,_,_,x=p.x:GetPoint(1)
                        room=math.min(room,x-11)
                    end
                    if s.label:GetUnboundedStringWidth()>room then
                        wraps=wraps+1
                        if wraps<4 then print(size,s.label:GetText(),s.label:GetUnboundedStringWidth(),room) end
                    end
                end
            end
        end
    end
end
print("Settings",bad,changes,wraps,counts)
assert(changes>=54 and counts>=14 and bad==0 and wraps==0,"Settings width or heading overflow")

-- Restore every tab, including screens added after a member last moved one.
local ui=pe.db.ui
ns.setFeature(ui,"undo",true)
local previous={}
for _,tab in ipairs(G.TABS) do
    local saved={}
    for i=#(tab.menu or {}),2,-1 do saved[#saved+1]=tab.menu[i] end
    ui.order[tab.key]=saved
    previous[tab.key]=table.concat(saved,",")
end
ui.hidden.calendar=true
ui.pins={"roster"}
G.stGoto("Window")
G.refreshSettings()
local button=G.choiceButtons["Menu order"]
assert(button and button:IsVisible() and button:GetText()=="A to Z","missing Menu order button")
local function click() button:GetScript("OnClick")(button) end
local function retained()
    assert(ui.hidden.calendar and #ui.pins==1 and ui.pins[1]=="roster" and ui.textSize==22)
end
local function original()
    retained()
    for key,s in pairs(previous) do assert(ui.order[key] and table.concat(ui.order[key],",")==s,key) end
end
original()
click()
original()
assert(pe.status:GetText():find("again") and not G.undoPending)
click()
retained()
assert(not next(ui.order) and G.undoPending)
for _,tab in ipairs(G.TABS) do
    assert(table.concat(G.tabCards(tab),",")==table.concat(tab.menu or {},","),tab.key)
end
click()
assert(pe.status:GetText():find("already") and not next(ui.order))
G.undoNow()
original()
G.stReset()
assert(not next(ui.order) and ui.hidden.calendar and ui.pins[1]=="roster")
print("Menu order confirmation, alphabetical defaults, empty order, Undo and page reset passed")

-- Title geometry under both font choices at the two window scale limits.
for _,fonts in ipairs({"Game","Guild"}) do
    FONTSET=fonts
    ui.fonts=fonts
    for _,scale in ipairs({.6,2}) do
        ui.scale=scale
        G.layout()
        G.paintShell()
        local sub,title=G.modern.sub,G.bannerTitle
        local a,ref,b,x,y=sub:GetPoint(1)
        assert(sub:GetText()=="UNDEAD LORDS" and ref==title)
        assert(a=="TOP" and b=="BOTTOM" and x==0 and y==-3,
            fonts.." at "..scale..": subtitle anchored "..a.." to "..b)
        local face=fonts=="Game" and "game" or G.fontFiles()
        assert(FONTOF(title)[1]==face and FONTOF(sub)[1]==face,fonts)
        assert(pe.frame.kSetScale[1]==scale)
        local offset=(sub:GetLeft()+sub:GetRight()-title:GetLeft()-title:GetRight())/2
        assert(math.abs(offset*scale)<.01,"subtitle center offset "..offset)
    end
end
print("Window title centered at both scales with Game and Guild fonts")
