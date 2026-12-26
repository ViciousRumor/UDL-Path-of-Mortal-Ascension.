local addonName, ns = ...
-- Black Ledger: an item in a box is a real item (0.252.0).
-- The mouse over it shows its tooltip, with what you wear in that place right beside it. A click keeps both open.
-- Shift-click puts its link in the chat line. It reads the game's item data and changes nothing.
setfenv(1, ns.panelEnv)

-- An item here is {item = name, id = number, tail = the link's numbers}. What the game is asked for.
function G.itemAsk(x)
    if not x then return nil end
    if x.tail then return "item:" .. x.tail end
    return x.id and "item:" .. x.id or x.item
end
-- Its link with name and color as the game writes it, and its picture. nil until the game has read the item.
function G.itemLink(x)
    local ask, info = G.itemAsk(x), C_Item and C_Item.GetItemInfo
    if not (ask and info) then return nil end
    local ok, name, link = pcall(info, ask)
    if not (ok and G.readable(name) and G.readable(link) and type(link) == "string" and link:find("|Hitem:", 1, true)) then return nil end
    local fine, _, _, _, _, icon = pcall(C_Item.GetItemInfoInstant or error, link)
    return link, fine and G.readable(icon) and icon or nil
end
-- What kind of thing it is, such as INVTYPE_HEAD.
function G.itemKind(ask)
    local ok, _, _, _, kind = pcall(C_Item and C_Item.GetItemInfoInstant or error, ask)
    return ok and G.readable(kind) and type(kind) == "string" and kind ~= "" and kind or nil
end
function G.itemWorn(slot)
    local ok, data = pcall(C_TooltipInfo and C_TooltipInfo.GetInventoryItem or error, "player", slot)
    local id = ok and type(data) == "table" and data.id
    if not (id and G.readable(id)) then return nil end
    return G.itemKind(id) or "worn"
end
function G.itemSame(a, b) return a ~= nil and b ~= nil and G.itemAsk(a) == G.itemAsk(b) end

-- Three tooltips of our own, so the game's tooltip is never touched: the item, and up to two that you wear.
function G.itemTips()
    if G.itemTip then return G.itemTip end
    G.itemTip = {}
    for i = 1, 3 do
        local t = CreateFrame("GameTooltip", "UDLBlackLedgerItemTip" .. i, UIParent, "GameTooltipTemplate")
        if t.SetFrameStrata then t:SetFrameStrata("TOOLTIP") end
        t.head = CreateFrame("Frame", nil, t)
        t.head:SetHeight(18)
        t.head:SetPoint("BOTTOMLEFT", t, "TOPLEFT", 0, 1)
        t.head:SetPoint("BOTTOMRIGHT", t, "TOPRIGHT", 0, 1)
        t.head.bg = t.head:CreateTexture(nil, "BACKGROUND")
        t.head.bg:SetAllPoints(t.head)
        t.head.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
        t.head.bg:SetVertexColor(.051, .047, .043, .96)
        t.head.fs = t.head:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        t.head.fs:SetPoint("LEFT", 6, 0)
        t.head.fs:SetTextColor(.847, .773, .655)
        G.itemTip[i] = t
    end
    return G.itemTip
end
-- Right of the box, else left of it, else under or over it, always whole on the screen.
function G.itemPlace(shown)
    local f, all, tall = G.box, 0, 0
    for _, t in ipairs(shown) do
        all = all + (tonumber((t:GetWidth())) or 0) + 4
        tall = math.max(tall, (tonumber((t:GetHeight())) or 0) + 20)
    end
    local k = f.GetEffectiveScale and UIParent.GetEffectiveScale and f:GetEffectiveScale() / UIParent:GetEffectiveScale() or 1
    local l, r, t, b = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
    if not (l and r and t and b) then l, r, t, b = 0, 390, 600, 400 end
    l, r, t, b = l * k, r * k, t * k, b * k
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    local x, y = ns.itemSpot(l, r, t, b, all, tall, w, h)
    for _, tip in ipairs(shown) do
        tip:ClearAllPoints()
        tip:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y - 19)
        x = x + (tonumber((tip:GetWidth())) or 0) + 4
    end
end
function G.itemShow(x)
    local tips, shown, ask = G.itemTips(), {}, G.itemAsk(x)
    for _, t in ipairs(tips) do t:Hide() end
    if not ask then return end
    local link = G.itemLink(x)
    local t = tips[1]
    t:SetOwner(UIParent, "ANCHOR_NONE")
    local ok = (link or x.id) and pcall(t.SetHyperlink, t, link or ask)
    if not ok then
        t:SetText(safeText(x.item or "This item"), .847, .773, .655)
        t:AddLine(G.practice and "Practice made this item up. Put up a real one by its link" or "The game has not read this item yet. Its link shows more", .91, .85, .76, true)
    end
    t.head.fs:SetText(G.itemPin and "Click its name again to close" or "Click to keep this open")
    t:Show()
    shown[1] = t
    local slots = ok and ns.itemReplaces(G.itemKind(link or ask) or "", G.itemWorn)
    for i, slot in ipairs(slots or {}) do
        local w = tips[i + 1]
        w:SetOwner(UIParent, "ANCHOR_NONE")
        local has = G.itemWorn(slot) and pcall(w.SetInventoryItem, w, "player", slot)
        if not has then w:SetText("Nothing", .91, .85, .76) end
        w.head.fs:SetText(#slots > 1 and "You wear now, " .. i .. " of " .. #slots or "You wear now")
        w:Show()
        shown[#shown+1] = w
    end
    G.itemPlace(shown)
end
function G.itemLeave()
    if G.itemPin then return G.itemShow(G.itemPin) end
    for _, t in ipairs(G.itemTip or {}) do t:Hide() end
end
function G.itemOff() G.itemPin = nil; G.itemLeave() end
function G.itemClick(x)
    if IsShiftKeyDown and IsShiftKeyDown() then
        local link, util = G.itemLink(x), _G.ChatFrameUtil
        if link and type(util) == "table" and util.InsertLink then pcall(util.InsertLink, link) end
        return
    end
    if G.itemSame(G.itemPin, x) then return G.itemOff() end
    G.itemPin = x
    G.itemShow(x)
end
function G.itemHit(f)
    local b = CreateFrame("Button", nil, f)
    b:SetScript("OnEnter", function(self) if self.item then G.itemShow(self.item) end end)
    b:SetScript("OnLeave", function() G.itemLeave() end)
    b:SetScript("OnClick", function(self) if self.item then G.itemClick(self.item) end end)
    return b
end
-- The name in the title becomes the item's own link, with its picture.
function G.itemTitle(f, x)
    if G.itemPin and x and f.link and f.link.item and G.itemSame(f.link.item, G.itemPin) and not G.itemSame(x, G.itemPin) then G.itemOff() end
    if not x then if f.link then f.link:Hide(); f.link.item = nil end return end
    if G.itemLast ~= G.itemAsk(x) then G.itemLast, G.itemTries = G.itemAsk(x), 0 end
    local link, icon = G.itemLink(x)
    if link then f.title:SetText((icon and "|T" .. icon .. ":14:14|t " or "") .. link)
    elseif x.id or x.item then G.itemLater() end
    if not f.link then f.link = G.itemHit(f) end
    f.link.item = x
    f.link:ClearAllPoints()
    f.link:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -8)
    f.link:SetSize(math.min(346, (tonumber((f.title:GetStringWidth())) or 200) + 6), 18)
    f.link:Show()
end
function G.itemRow(f, row, x, y, room)
    if not x then if row.hit then row.hit:Hide(); row.hit.item = nil end return end
    if not row.hit then row.hit = G.itemHit(f) end
    row.hit.item = x
    row.hit:ClearAllPoints()
    row.hit:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -y - 1)
    row.hit:SetSize(math.max(20, math.min(room, (tonumber((row.fs:GetStringWidth())) or 200) + 4)), 16)
    row.hit:Show()
end
-- The game reads an item it has not seen a moment after it is asked. Looked at again five times, then left.
function G.itemLater()
    if G.itemWait or (G.itemTries or 0) >= 5 then return end
    G.itemWait, G.itemTries = true, (G.itemTries or 0) + 1
    C_Timer.After(1, function() G.itemWait = nil; G.boxFill() end)
end
