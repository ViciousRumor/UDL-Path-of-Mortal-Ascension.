local addonName, ns = ...
-- Black Ledger: an item in a box is a real item (0.252.0).
-- The mouse over it shows its tooltip, with what you wear in that place right beside it. A click keeps both open.
-- Shift-click puts its link in the chat line. It reads the game's item data and changes nothing.
setfenv(1, ns.panelEnv)

-- An item here is {item = name, id = number, tail = the link's numbers}. What the game is asked for. Parts of it may come
-- from another member, so only a sound number or a plain name is asked for.
function G.itemAsk(x)
    if not x then return nil end
    if x.tail then return "item:" .. x.tail end
    local id = ns.itemId(x.id)
    if id then return "item:" .. id end
    return type(x.item) == "string" and x.item ~= "" and #x.item <= 60 and not x.item:find("[|%c]") and x.item or nil
end
-- Its link with name and color as the game writes it, and its picture. nil until the game has read the item.
function G.itemLink(x)
    local ask = G.itemAsk(x)
    local info = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
    if not (ask and info) then return nil end
    local ok, name, link = pcall(info, ask)
    if not (ok and G.readable(name) and G.readable(link) and type(link) == "string" and link:find("|Hitem:", 1, true)) then return nil end
    local instant = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
    local fine, _, _, _, _, icon
    if instant then fine, _, _, _, _, icon = pcall(instant, link) end
    return link, fine and G.readable(icon) and icon or nil
end
-- What kind of thing it is, such as INVTYPE_HEAD.
function G.itemKind(ask)
    local instant = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
    if not instant then return nil end
    local ok, _, _, _, kind = pcall(instant, ask)
    return ok and G.readable(kind) and type(kind) == "string" and kind ~= "" and kind or nil
end
function G.itemWorn(slot)
    local id = nil
    if C_TooltipInfo and C_TooltipInfo.GetInventoryItem then
        local data = ns.gameObject(C_TooltipInfo.GetInventoryItem, "player", slot)
        if type(data) == "table" then id = G.readableOr(data.id) end
    elseif _G.GetInventoryItemID then
        local ok, raw = pcall(_G.GetInventoryItemID, "player", slot)
        if ok then id = G.readableOr(raw) end
    end
    if not id then return nil end
    return G.itemKind(id) or "worn"
end
function G.itemSame(a, b)
    local x = G.itemAsk(a)
    return x ~= nil and x == G.itemAsk(b)
end
-- A width or height the game lets the addon read, else what to take for it.
function G.itemNum(v, other)
    local n = G.readable(v) and tonumber(v)
    return n and n > 0 and n or other
end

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
        t.head.bg = t.head:CreateTexture(nil, "BACKGROUND")
        t.head.bg:SetAllPoints(t.head)
        t.head.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
        t.head.bg:SetVertexColor(.051, .047, .043, .96)
        t.head.fs = t.head:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        t.head.fs:SetPoint("LEFT", 6, 0)
        t.head.fs:SetTextColor(.847, .773, .655)
        t.x = CreateFrame("Button", nil, t.head, "UIPanelCloseButton")
        t.x:SetSize(18, 18)
        t.x:SetPoint("RIGHT", t.head, "RIGHT", 0, 0)
        G.lookClose(t.x)
        t.x:SetScript("OnClick", function() G.itemClose(t) end)
        G.itemTip[i] = t
    end
    return G.itemTip
end
-- Beside the box, always whole on the screen, and never over each other. ns.itemSpots picks the places.
function G.itemPlace(shown)
    local f, size, wide, tall = G.box, {}, 0, 0
    for i, t in ipairs(shown) do
        local w = math.max(G.itemNum(t:GetWidth(), 220), G.itemNum(t.head.fs:GetStringWidth(), 150) + 30)   -- 18 for its x
        t.head:SetWidth(w)
        size[i] = {w, G.itemNum(t:GetHeight(), 120) + 20}
        wide, tall = wide + w + 4, math.max(tall, size[i][2])
    end
    local k = f and (G.itemNum(f.GetEffectiveScale and f:GetEffectiveScale(), 1) / G.itemNum(UIParent.GetEffectiveScale and UIParent:GetEffectiveScale(), 1)) or 1
    local l, r, t, b = f and f:GetLeft(), f and f:GetRight(), f and f:GetTop(), f and f:GetBottom()
    if not (l and r and t and b) then l, r, t, b = 0, 390, 600, 400 end
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    -- More than the whole screen holds: they are drawn smaller.
    local small = math.min(1, w / wide, h / tall)
    for _, s in ipairs(size) do s[1], s[2] = s[1] * small, s[2] * small end
    for i, at in ipairs(ns.itemSpots(l * k, r * k, t * k, b * k, size, w, h)) do
        local tip = shown[i]
        if tip.SetScale then tip:SetScale(small) end
        tip:ClearAllPoints()
        tip:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", at[1] / small, at[2] / small - 19)
    end
end
function G.itemHide()
    G.itemNow, G.itemShown = nil, nil
    for _, t in ipairs(G.itemTip or {}) do t:Hide() end
end
-- The x of a tooltip: the item's own closes them all, one of what you wear closes alone.
function G.itemClose(t)
    if t == G.itemTips()[1] then return G.itemOff() end
    t:Hide()
    for i, o in ipairs(G.itemShown or {}) do if o == t then table.remove(G.itemShown, i) break end end
    if G.itemShown then G.itemPlace(G.itemShown) end
end
function G.itemKey(x) return tostring(G.itemAsk(x)) .. (G.itemLink(x) or "") end
function G.itemShow(x)
    G.itemHide()
    local tips, shown, ask = G.itemTips(), {}, G.itemAsk(x)
    if not ask then return end
    local link = G.itemLink(x)
    if not link then G.itemLater(ask) end
    local t = tips[1]
    t:SetOwner(UIParent, "ANCHOR_NONE")
    local ok = (link or ask:find("^item:")) and pcall(t.SetHyperlink, t, link or ask)
    if ok then t:Show(); ok = t:IsShown() end   -- the game hides a tooltip it has no words for
    if not ok then
        t:SetOwner(UIParent, "ANCHOR_NONE")
        t:SetText(safeText(x.item or "This item"), .847, .773, .655)
        t:AddLine(G.practice and "Practice made this item up. Put up a real one by its link" or "The game has not read this item yet. Its link shows more", .91, .85, .76, true)
        t:Show()
    end
    t.head.fs:SetText(G.itemSame(G.itemPin, x) and "Kept open" or "Click to keep this open")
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
    -- An x only where it can be reached: without a click they close as the mouse leaves the name.
    for _, o in ipairs(shown) do o.x:SetShown(G.itemSame(G.itemPin, x)) end
    G.itemNow, G.itemShown = G.itemKey(x), shown
    G.itemPlace(shown)
end
-- What should be open now: the item under the mouse, else the one kept open, and only while the box still shows it.
-- Called after every fill, so a new page, a new item or a changed row never leaves an old tooltip behind.
function G.itemCheck()
    local f, over, pin = G.box, G.itemOver, nil
    if not f then return end
    -- The item left while the box was dragged by it: the box is let go, as a hidden button never hears the end.
    if G.itemDrag and not G.itemDrag:IsShown() then G.itemDrag = nil return f:GetScript("OnDragStop")(f) end
    if over and not (over.item and over:IsShown()) then over = nil end
    if G.itemPin then
        if f.link and f.link:IsShown() and G.itemSame(f.link.item, G.itemPin) then pin = f.link.item end
        for _, r in ipairs(f.rows) do if not pin and r.hit and r.hit:IsShown() and G.itemSame(r.hit.item, G.itemPin) then pin = r.hit.item end end
    end
    G.itemOver, G.itemPin = over, pin
    local want = over and over.item or pin
    if not want then return G.itemHide() end
    if G.itemNow ~= G.itemKey(want) then G.itemShow(want) else G.itemPlace(G.itemShown) end
end
function G.itemOff() G.itemPin, G.itemOver = nil, nil; G.itemHide() end
function G.itemClick(x)
    if IsShiftKeyDown and IsShiftKeyDown() then
        local link, util = G.itemLink(x), _G.ChatFrameUtil
        if link then
            if type(util) == "table" and util.InsertLink then pcall(util.InsertLink, link)
            elseif _G.ChatEdit_InsertLink then pcall(_G.ChatEdit_InsertLink, link) end
        end
        return
    end
    if G.itemSame(G.itemPin, x) then return G.itemOff() end
    G.itemPin = x
    G.itemShow(x)
end
function G.itemHit(f)
    local b = CreateFrame("Button", nil, f)
    b:SetScript("OnEnter", function(self) if self.item then G.itemOver = self; G.itemShow(self.item) end end)
    b:SetScript("OnLeave", function(self) if G.itemOver == self then G.itemOver = nil end G.itemCheck() end)
    b:SetScript("OnClick", function(self) if self.item then G.itemClick(self.item) end end)
    -- It lies over the place where the box is dragged, so a drag here moves the box too.
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", function(self) G.itemDrag = self; f:GetScript("OnDragStart")(f) end)
    b:SetScript("OnDragStop", function() G.itemDrag = nil; f:GetScript("OnDragStop")(f) end)
    return b
end
-- The name in the title becomes the item's own link, with its picture. Words before it stay.
function G.itemTitle(f, x)
    local ask = G.itemAsk(x)
    if not ask then if f.link then f.link:Hide(); f.link.item = nil end return end
    local link, icon = G.itemLink(x)
    if link then
        link = (icon and "|T" .. icon .. ":14:14|t " or "") .. link
        local text, name = tostring(f.title:GetText() or ""), safeText(x.item or "")
        local a, b = nil, nil
        if name ~= "" then a, b = text:find(name, 1, true) end
        f.title:SetText(a and text:sub(1, a - 1) .. link .. text:sub(b + 1) or link)
    else
        -- The game has not read it yet, or only its name was typed: in brackets, so it still looks like what it is.
        local text, name = tostring(f.title:GetText() or ""), safeText(x.item or "")
        local a, b = nil, nil
        if name ~= "" then a, b = text:find(name, 1, true) end
        if a and text:sub(a - 1, a - 1) ~= "[" then f.title:SetText(text:sub(1, a - 1) .. "[" .. name .. "]" .. text:sub(b + 1)) end
        G.itemLater(ask)
    end
    if not f.link then f.link = G.itemHit(f) end
    f.link.item = x
    f.link:ClearAllPoints()
    f.link:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -8)
    f.link:SetSize(math.min(346, G.itemNum(f.title:GetStringWidth(), 200) + 6), math.max(18, G.itemNum(f.title:GetStringHeight(), 14) + 2))
    f.link:Show()
end
function G.itemRow(f, row, x, y, room)
    if not G.itemAsk(x) then if row.hit then row.hit:Hide(); row.hit.item = nil end return end
    if not row.hit then row.hit = G.itemHit(f) end
    row.hit.item = x
    row.hit:ClearAllPoints()
    row.hit:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -y - 1)
    row.hit:SetSize(math.max(1, math.min(room, G.itemNum(row.fs:GetStringWidth(), 200) + 4)), math.max(16, G.itemNum(row.fs:GetStringHeight(), 12) + 2))
    row.hit:Show()
end
-- The game reads an item it has not seen a moment after it is asked. Each item is looked at again five times, then left.
function G.itemLater(ask)
    G.itemTries = G.itemTries or {}
    if G.itemWait or (G.itemTries[ask] or 0) >= 5 then return end
    G.itemWait, G.itemTries[ask] = true, (G.itemTries[ask] or 0) + 1
    C_Timer.After(1, function() G.itemWait = nil; G.boxFill() end)
end
