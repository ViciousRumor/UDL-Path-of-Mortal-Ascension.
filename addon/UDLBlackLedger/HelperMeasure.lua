local _, ns = ...

-- The same path can be returned as a file ID. Ask this client once, only
-- during a scan, without changing the texture being inspected.
local whiteReference
local function isWhiteFile(path)
    if type(path)=="string" then
        return path:upper():gsub("/", "\\"):gsub("%.BLP$", "")=="INTERFACE\\BUTTONS\\WHITE8X8"
    end
    if type(path)~="number" or path<=0 then return false end
    if not whiteReference then
        whiteReference = UIParent:CreateTexture(nil,"BACKGROUND")
        whiteReference:Hide()
        whiteReference:SetTexture("Interface\\Buttons\\WHITE8X8")
    end
    return path==whiteReference:GetTexture()
end

-- Fixed kinds: label, caption, texture, page, card, bar, tracker line, control.
-- The last digit is a cell in a three by three grid, top left first.
-- A zero means the client did not expose a position. Never save coordinates.
local function cell(x,root)
    local w,h = root:GetWidth(),root:GetHeight()
    if w<=0 or h<=0 then return 0 end
    local across = ((x:GetLeft()+x:GetRight())*.5-root:GetLeft())/w
    local down = (root:GetTop()-(x:GetTop()+x:GetBottom())*.5)/h
    return 1+math.min(2,math.max(0,math.floor(across*3)))+3*math.min(2,math.max(0,math.floor(down*3)))
end
function ns.helperControl(kind,x,root)
    local ok,place = pcall(cell,x,root)
    return 60000+10*kind+(ok and place or 0)
end

-- Called by a deliberate screen scan only. No label, tracker text, texture path
-- or error message leaves this function.
function ns.helperMeasure(root, frame, G, ui, refresh)
    local m = {clip=0, shortened=0, white=0, wide=0, scroll=0, tip=0, unread=0, measured=0, details={}}
    local labels, visited, controls, shorter = {}, {}, {}, {}
    local function read(v)
        if issecretvalue and issecretvalue(v) then error("blocked") end
        return v
    end
    local function px(n)
        return math.min(65535, math.max(0, math.floor((n or 0) + .5)))
    end
    local function issue(field, reason, kind, x, actual, room, high, available)
        m[field] = m[field] + 1
        local list = field=="shortened" and shorter or m.details
        if #list < 32 then
            list[#list+1] = {reason, ns.helperControl(kind,x,root), px(actual), px(room), px(high), px(available)}
        end
    end
    local function guard(fn, ...)
        if not pcall(fn, ...) then issue("unread", 8, 8, (...)) end
    end
    local function visible(x)
        if x.IsVisible then return read(x:IsVisible()) end
        return not x.IsShown or read(x:IsShown())
    end
    local function alpha(x)
        local a = x.GetEffectiveAlpha and read(x:GetEffectiveAlpha())
        return a or (x.GetAlpha and read(x:GetAlpha())) or 1
    end
    local function rect(x)
        if x.GetLeft and x.GetRight and x.GetBottom and x.GetTop then
            local l, r = read(x:GetLeft()), read(x:GetRight())
            local b, t = read(x:GetBottom()), read(x:GetTop())
            if l and r and b and t then return {l,r,b,t} end
        end
    end
    local function intersect(a,b)
        if not a or not b then return a or b end
        return {math.max(a[1],b[1]),math.min(a[2],b[2]),math.max(a[3],b[3]),math.min(a[4],b[4])}
    end
    local function outside(box)
        return box and (box[1]>=box[2] or box[3]>=box[4])
    end
    local function dimensions(x)
        return read(x:GetWidth()), read(x:GetHeight())
    end
    local function label(x)
        local w,h = dimensions(x)
        local width = x.GetStringWidth and read(x:GetStringWidth())
        local high = x.GetStringHeight and read(x:GetStringHeight())
        local cut
        if x.IsTruncated then cut = read(x:IsTruncated()) end
        -- The client's verdict takes precedence over the unwrapped length.
        if cut then return 1,width,w,high,h end
        if cut == nil then
            if high and h and h>0 and high>h+2 then return 3,width,w,high,h end
            local limit = x.GetMaxLines and read(x:GetMaxLines()) or 0
            local wraps = x.CanWordWrap and read(x:CanWordWrap())
            local count = x.GetNumLines and read(x:GetNumLines()) or 0
            if wraps==false or limit>0 and count>=limit or limit==1 then
                local raw = x.GetUnboundedStringWidth and read(x:GetUnboundedStringWidth()) or width
                if raw and w and w>0 and raw>w+1 then return 2,raw,w,high,h end
            end
        end
        return 0,width,w,high,h
    end
    local function white(x, host, viewport)
        local path = x.GetTexture and read(x:GetTexture())
        local opacity = alpha(x)
        if opacity <= .10 then return end
        if not isWhiteFile(path) then return end
        if x.GetVertexColor then
            local r,g,b,a = x:GetVertexColor()
            if read(r)~=nil and (r<.99 or read(g)<.99 or read(b)<.99) then return end
            opacity = opacity * (read(a) or 1)
        end
        if opacity <= .10 then return end
        local w,h = dimensions(x)
        local area = intersect(intersect(viewport,rect(host)),rect(x))
        if w and h and w>2 and h>2 and (not area or area[2]-area[1]>2 and area[4]-area[3]>2) then
            issue("white",4,3,x,w,0,h,0)
        end
    end
    local function region(x, host, viewport, page)
        if controls[x] then return end
        controls[x] = true
        if not visible(x) then return end
        local kind = x:GetObjectType()
        if kind=="Texture" then white(x,host,viewport)
        elseif page and kind=="FontString" and alpha(x)>0 then
            if outside(intersect(viewport,rect(x))) then return end
            local text = read(x:GetText())
            if not text or text=="" then return end
            local why,width,w,high,h = label(x)
            m.measured = m.measured+1
            labels[#labels+1] = px(width).."."..px(high).."."..px(w)
            if why>0 then
                -- The native caption is also a region. It still matters if
                -- the caption itself is clipped, even on its own button.
                local button = host:GetObjectType()=="Button" or host:GetObjectType()=="CheckButton"
                local caption = button and (host.label==x or host.GetFontString and host:GetFontString()==x)
                local source = x.udlFullOnHover
                if source==true then source=host end
                if source and visible(source) and source.GetScript and source:GetScript("OnEnter") then
                    issue("shortened",9,caption and 2 or 1,x,width,w,high,h)
                else
                    issue("clip",why,caption and 2 or 1,x,width,w,high,h)
                end
            end
        end
    end
    local function overflow(child, parent, kind)
        local w, room = read(child:GetWidth()), read(parent:GetWidth())
        if w and room and room>0 and w>room+2 then issue("wide",5,kind or 4,child,w,room) end
    end
    local function scroll(f,page)
        -- Side lists can be outside the page itself. Check their native
        -- template bars too, even on a refresh where scroll position is kept.
        local range = f.GetVerticalScrollRange and read(f:GetVerticalScrollRange())
        if range and range>=0 and range<=.05 then
            local name = f.GetName and read(f:GetName())
            local bar = type(f.ScrollBar)=="table" and f.ScrollBar or (name and _G[name.."ScrollBar"])
            if type(bar)=="table" and visible(bar) and alpha(bar)>.10 then
                issue("scroll",10,6,bar)
            end
        end
        if not page then return end
        local child = f.GetScrollChild and read(f:GetScrollChild())
        if child and visible(child) then
            guard(overflow,child,f)
            if child:GetObjectType()=="EditBox" then return end
        end
        if refresh then return end
        local at = f.GetVerticalScroll and read(f:GetVerticalScroll())
        if at and at>1 and range and range>1 then issue("scroll",6,4,f,at,0) end
    end
    local function walk(f,viewport,page)
        if visited[f] or not visible(f) then return end
        visited[f] = true
        local scroller = f:GetObjectType()=="ScrollFrame"
        if scroller or f==root or (f.DoesClipChildren and read(f:DoesClipChildren())) then
            viewport = intersect(viewport,rect(f))
            if outside(viewport) then return end
        end
        if scroller then guard(scroll,f,page) end
        if page then
            if f == root and f ~= frame then
                local parent = f.GetParent and read(f:GetParent()) or frame
                if parent then guard(overflow,f,parent) end
            end
            for _,card in ipairs(f.lookCards or {}) do
                if card.at and (not card.fill or card.fill.shown) then guard(overflow,card.at,f,5) end
            end
        end
        for _,x in ipairs({f:GetRegions()}) do guard(region,x,f,viewport,page) end
        for _,child in ipairs({f:GetChildren()}) do guard(walk,child,viewport,page) end
    end
    -- Compare the actual hover selection against the label's independent
    -- clipping verdict. Never hover the mouse, open a tooltip or change focus.
    local function tracker(f)
        if not visible(f) then return end
        local shown = {}
        if G.trackerTipLines then
            for _,v in ipairs(G.trackerTipLines(f)) do shown[read(v)] = true end
        end
        if f.cutTip and GameTooltip and visible(GameTooltip) and GameTooltip:GetOwner()==f then
            for i=2,GameTooltip:NumLines() do
                local line = _G["GameTooltipTextLeft"..i]
                local text = line and read(line:GetText())
                if text then shown[text] = true end
            end
        end
        for _,x in ipairs(f.lines or {}) do
            if visible(x) then
                local text = read(x:GetText())
                if text and shown[text] and label(x)==0 then issue("tip",7,7,x) end
            end
        end
    end
    guard(walk,root,nil,true)
    if frame and frame~=root then guard(walk,frame,nil,false) end
    for _,f in pairs(G.trackerFrames or {}) do
        guard(tracker,f)
        guard(walk,f,nil,false)
    end
    -- A deliberate shortening must never displace a warning.
    for i=1,math.min(#shorter,32-#m.details) do m.details[#m.details+1]=shorter[i] end
    m.labels = table.concat(labels,",")
    m.motion = (G.lookNow and G.lookNow().motion or not G.lookNow and ui.skinMotion) and 1 or 0
    m.order = next(ui.order or {}) and 1 or 0
    return m
end
