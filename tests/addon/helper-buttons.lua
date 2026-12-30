-- Synthetic buttons reproduce the region walk in the game, without any saved book.
local f = assert(io.open("tests/addon/panel.lua", "rb"))
local src = f:read("*a"):gsub("\r\n", "\n")
f:close()
src = src:sub(1, assert(src:find("local vigil, morth, rumor = newClient", 1, true)) - 1)
local c = assert(loadstring(src .. "return newClient('Rumor')"))()
local e, p, g = c.env, c.ns.panelEnv, c.ns.panel
e.geometry = true
g.nav = {tab = "home"}
g.openWindow()
local view = e.CreateFrame("Frame", nil, e.UIParent)
p.views.synthetic = view
local a = e.CreateFrame("Button", nil, view, "UIPanelButtonTemplate")
a:SetSize(80, 24)
a:SetPoint("CENTER", e.UDLBlackLedgerFrame, "CENTER", -60, 0)
a.helpName = "First"
a:SetText("Old")
local label = a:GetFontString()
assert(label and label == a:GetRegions(), "GetRegions must return the native button FontString")
a:SetText("First")
assert(a:GetFontString() == label and label:GetText() == "First" and select("#", a:GetRegions()) == 1)
local b = e.CreateFrame("Button", nil, view, "UIPanelButtonTemplate")
b:SetSize(80, 24)
b:SetPoint("LEFT", a, "RIGHT", 10, 0)
b.helpName = "Second"
b:SetText("Second")
local function expect(count, word)
    local found = assert(g.fitProblems("synthetic"))
    assert(#found == count and (not word or found[1]:find(word, 1, true)), "unexpected overlaps: " .. table.concat(found, ", "))
end
expect(0)
label:ClearAllPoints()
label:SetPoint("CENTER", b, "CENTER")
expect(1, "First")
label:Hide()
local loose = view:CreateFontString()
loose:SetText("Loose")
loose:SetPoint("CENTER", b, "CENTER")
expect(1, "Loose")
print("Button labels passed: native, foreign and loose words")
