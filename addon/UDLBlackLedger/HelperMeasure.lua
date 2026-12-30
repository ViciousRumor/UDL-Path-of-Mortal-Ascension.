local _, ns = ...

-- Called by a deliberate screen scan only. No label, tracker text, texture path
-- or error message leaves this function. Control numbers are traversal positions.
function ns.helperMeasure(root, frame, G, ui, refresh)
    local m = {clip=0, white=0, wide=0, scroll=0, tip=0, unread=0, measured=0, details={}}
    local labels, visited, controls, serial = {}, {}, {}, 0
    local function read(v)
        if issecretvalue and issecretvalue(v) then error("blocked") end
        return v
    end
    local function px(n)
        return math.min(65535, math.max(0, math.floor((n or 0) + .5)))
    end
    local function issue(field, reason, actual, room, high, available)
        m[field] = m[field] + 1
        if #m.details < 8 then
            m.details[#m.details+1] = {reason, px(serial), px(actual), px(room), px(high), px(available)}
        end
    end
    local function guard(fn, ...)
        if not pcall(fn, ...) then issue("unread", 8) end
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
        if not (path == 130937 or type(path)=="string" and path:upper():match("WHITE8X8%.?%w*$")) then
            if not x.GetColorTexture then return end
            local r,g,b,a = x:GetColorTexture()
            if read(r)~=1 or read(g)~=1 or read(b)~=1 then return end
            opacity = opacity * (read(a) or 1)
        end
        if x.GetVertexColor then
            local r,g,b,a = x:GetVertexColor()
            if read(r)~=nil and (r<.99 or read(g)<.99 or read(b)<.99) then return end
            opacity = opacity * (read(a) or 1)
        end
        if opacity <= .10 then return end
        local w,h = dimensions(x)
        local area = intersect(intersect(viewport,rect(host)),rect(x))
        if w and h and w>2 and h>2 and (not area or area[2]-area[1]>2 and area[4]-area[3]>2) then
            issue("white",4,w,0,h,0)
        end
    end
    local function region(x, host, viewport, page)
        if controls[x] then return end
        controls[x] = true
        serial = serial+1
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
            if why>0 then issue("clip",why,width,w,high,h) end
        end
    end
    local function overflow(child, parent)
        local w, room = read(child:GetWidth()), read(parent:GetWidth())
        if w and room and room>0 and w>room+2 then issue("wide",5,w,room) end
    end
    local function scroll(f)
        local child = f.GetScrollChild and read(f:GetScrollChild())
        if child and visible(child) then
            guard(overflow,child,f)
            if child:GetObjectType()=="EditBox" then return end
        end
        if refresh then return end
        local at = f.GetVerticalScroll and read(f:GetVerticalScroll())
        local range = f.GetVerticalScrollRange and read(f:GetVerticalScrollRange())
        if at and at>1 and range and range>1 then issue("scroll",6,at,0) end
    end
    local function walk(f,viewport,page)
        if visited[f] or not visible(f) then return end
        visited[f] = true
        serial = serial+1
        local scroller = f:GetObjectType()=="ScrollFrame"
        if scroller or f==root or (f.GetClipsChildren and read(f:GetClipsChildren())) then
            viewport = intersect(viewport,rect(f))
            if outside(viewport) then return end
        end
        if page then
            if f == root and f ~= frame then
                local parent = f.GetParent and read(f:GetParent()) or frame
                if parent then guard(overflow,f,parent) end
            end
            if scroller then guard(scroll,f) end
            for _,card in ipairs(f.lookCards or {}) do
                if card.at and (not card.fill or card.fill.shown) then guard(overflow,card.at,f) end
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
            serial = serial+1
            if visible(x) then
                local text = read(x:GetText())
                if text and shown[text] and label(x)==0 then issue("tip",7) end
            end
        end
    end
    guard(walk,root,nil,true)
    if frame and frame~=root then guard(walk,frame,nil,false) end
    for _,f in pairs(G.trackerFrames or {}) do
        guard(tracker,f)
        guard(walk,f,nil,false)
    end
    m.labels = table.concat(labels,",")
    m.motion = (G.lookNow and G.lookNow().motion or not G.lookNow and ui.skinMotion) and 1 or 0
    m.order = next(ui.order or {}) and 1 or 0
    return m
end
