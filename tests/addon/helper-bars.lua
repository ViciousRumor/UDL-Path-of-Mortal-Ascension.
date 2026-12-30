-- Emulate the native template, including clients that expose only the named slider.
local file = assert(io.open("tests/addon/panel.lua", "rb"))
local source = file:read("*a"):gsub("\r\n","\n")
file:close()
source = source:sub(1,assert(source:find("local vigil, morth, rumor = newClient",1,true))-1)
source = source:gsub("env.CreateFrame = function%(kind, name, parent%)", "env.CreateFrame = function(kind, name, parent, template)",1)
source = source:gsub('local w = widget%(kind, name%); rawset%(w, "parentFrame", parent%)', [[
        local w = widget(kind, name); rawset(w, "parentFrame", parent)
        if template == "UIPanelScrollFrameTemplate" then
            env.nativeAreas = env.nativeAreas or {}
            table.insert(env.nativeAreas, w)
            local bar = widget("Slider", name and name.."ScrollBar")
            w.testBar = bar
            if not name or #env.nativeAreas%%2==1 then w.ScrollBar=bar end
            w.testRange = 0
            w.GetVerticalScrollRange = function(self) return self.testRange end
            w.SetScrollChild = function(self,child) self.testChild = child end
            w.UpdateScrollChildRect = function(self)
                local range = math.max(0,self.testChild:GetHeight()-self:GetHeight())
                self.scripts.OnScrollRangeChanged(self,0,range)
            end
            -- The template may turn the bar on even when the last row fits.
            w:SetScript("OnScrollRangeChanged", function(self, _, value)
                self.testRange=value
                bar:Show()
            end)
            w:SetScript("OnShow",function() bar:Show() end)
        end
]],1)
local c = assert(loadstring(source.."return newClient('Rumor')"))()
local e,g = c.env,c.ns.panel
e.geometry=true
g.nav={tab="home"}
g.openWindow()
g.stGoto("Text")
local area = assert(e.UDLBlackLedgerSettingsSide)
local list = assert(g.settingsSideList)
local bar = assert(area.testBar)
assert(list:GetHeight() < area:GetHeight(), "Text needs a short Settings list")
assert(not bar:IsShown(), "short Settings list shows a native scroll bar")
-- Relayout can precede the game's range event. Also test an exact fit.
local room = list:GetHeight()
area.GetHeight = function() return room end
for _,extra in ipairs({0,-30,0,30}) do
    room = list:GetHeight()+extra
    g.layout()
    assert(bar:IsShown()==(extra<0), "Settings list did not follow its height")
end
for _,key in ipairs({"news","roster","ranks","chronicles","settings"}) do g.openView(key) end
assert(#e.nativeAreas>25)
for _,f in ipairs(e.nativeAreas) do
    for _,range in ipairs({0,32,0,.01,105,0}) do
        f.scripts.OnScrollRangeChanged(f,0,range)
        local expected=range>.05
        assert(f.testRange==range, "template handler was replaced")
        assert(f.testBar:IsShown()==expected,f:GetName() or "unnamed list")
        f:Hide()
        f:Show()
        -- An editor can size its child on show, changing the range immediately.
        assert(f.testBar:IsShown()==(f.testRange>.05),f:GetName() or "reopened list")
    end
end
print("Native scroll bars follow list height",#e.nativeAreas)
