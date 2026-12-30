-- Exercise real fit warnings on a synthetic calendar. Only numeric codes
-- for the kind and grid location may cross into helper measurements.
PAGESWAIT=true
local file=assert(io.open("tests/addon/panel.lua","rb"))
local src=file:read("*a")
file:close()
local cut=assert(src:find("local vigil, morth, rumor = newClient",1,true))
local c=assert(loadstring(src:sub(1,cut-1).."return newClient('Rumor')"))()
local e,g,p=c.env,c.ns.panel,c.ns.panelEnv
e.geometry=true
g.nav={tab="home"}
g.openWindow()
local index
for i=1,g.helperRead("count") do if g.helperRead("key",i)=="calendar" then index=i end end
local view=p.views.calendar
local button=e.CreateFrame("Button",nil,view,"UIPanelButtonTemplate")
button.helpName="Private button"
button:SetSize(90,24)
button:SetPoint("CENTER",view,"CENTER")
button:SetText("Private")
local label=view:CreateFontString(nil,"OVERLAY","UDLFontNormal")
label:SetText("Private words")
local function expect(anchor,x,y,reason,position)
    label:ClearAllPoints()
    label:SetPoint("CENTER",view,anchor,x,y)
    local key,count,_,_,m=g.helperRead("screen",assert(index),12)
    assert(key=="calendar" and count>0,"missing fit warning")
    local found=false
    for _,row in ipairs(m.details) do
        for _,n in ipairs(row) do assert(type(n)=="number") end
        if row[1]==reason and row[2]==60010+position then found=true end
    end
    assert(found,"missing fit detail "..reason)
end
expect("CENTER",0,0,11,5)
expect("BOTTOM",0,-25,12,8)
expect("RIGHT",25,0,13,6)
print("Fit warnings identify the label and its position without saving its words")
