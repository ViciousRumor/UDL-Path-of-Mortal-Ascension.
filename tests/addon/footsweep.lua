-- Job 21 Stage A. From the repo root, lua5.1 tests/addon/footsweep.lua
-- Optional arguments: practice rank, then a screen key or all, then one text size.
-- Example: lua5.1 tests/addon/footsweep.lua officer membernotes 12
-- Test the live window's supported scale range. The panel is fixed at 736
-- logical units, so the displayed widths are 441.6 and 1472 pixels.
local rank, only, textSize = arg[1], arg[2], tonumber(arg[3])
local ranks = rank and {rank} or {"recruit", "initiate", "squire", "knight", "officer", "arch lich"}
local sizes = textSize and {textSize} or {10,11,12,13,14}
local all = not only or only == "all"
local cases, pages, redraws, footers, scrolls, redirects, failures = 0,0,0,0,0,0,0
local seen, reached = {}, {}
local function words(w)
    return (tostring(w.text or ""):gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("\n.*",""))
end
local function name(w)
    local t = words(w)
    return (t ~= "" and t:sub(1,40)) or w.name or w.kind
end
local function say(key, problem, detail)
    local id = key .. ": " .. problem
    if seen[id] then return end
    seen[id] = true
    failures = failures + 1
    print("FAIL", id, detail)
end
local function snapshot(view, key, stamp, previous, G)
    RCACHE = {}
    local vl, vr, vb, vt = view:GetLeft(), view:GetRight(), view:GetBottom(), view:GetTop()
    assert(vl and vr and vb and vt and vr>vl and vt>vb, "no view geometry for " .. key)
    local foot, areas, positions = {}, {}, {}
    local function add(x)
        if not x:IsShown() then return end
        local kind = x:GetObjectType()
        if kind ~= "EditBox" and kind ~= "Button" and kind ~= "Frame" and kind ~= "ScrollFrame" and kind ~= "FontString" then return end
        if kind == "FontString" and words(x) == "" then return end
        local bottom, top = false, false
        for j = 1,x:GetNumPoints() do
            local p, rel, rp = x:GetPoint(j)
            if rel == view and rp then
                if rp:find("BOTTOM") then bottom = true end
                if rp:find("TOP") then top = true end
            end
        end
        if not bottom or (kind == "Frame" and top) then return end
        local l, r, b, t = x:GetLeft(), x:GetRight(), x:GetBottom(), x:GetTop()
        if not l then say(key, "missing geometry for " .. name(x), stamp); return end
        local item = {w=x,l=l-vl,r=r-vl,b=b-vb,t=t-vb}
        local list = (kind == "ScrollFrame" and top) and areas or foot
        list[#list+1] = item
        if os.getenv("DUMP") and not previous then
            print(key, name(x), kind, item.l, item.r, item.b, item.t, vr-vl, vt-vb)
        end
        positions[x] = item
        if previous then
            local old = previous[x]
            if not old then say(key, "appeared " .. name(x), stamp)
            elseif math.abs(old.l-item.l) > .05 or math.abs(old.r-item.r) > .05
                or math.abs(old.b-item.b) > .05 or math.abs(old.t-item.t) > .05 then
                say(key, "moved " .. name(x), stamp .. (" from %.2f,%.2f..%.2f,%.2f to %.2f,%.2f..%.2f,%.2f"):format(old.l,old.b,old.r,old.t,item.l,item.b,item.r,item.t))
            end
        end
        -- Settings extends the viewport six units into the gutter and
        -- leaves the same six units empty at the end of each row.
        local pad = (x == G.settingsScroll and G.stWide) and 6 or 0
        if r-l <= 0 or t-b <= 0 or l < vl-.05 or r-pad > vr+.05 or b < vb-.05 or t > vt+.05 then
            say(key, "clipped " .. name(x), stamp .. (" at %.2f,%.2f..%.2f,%.2f in %.2f x %.2f"):format(item.l,item.b,item.r,item.t,vr-vl,vt-vb))
        end
        if kind == "Button" and TEXTWIDTH(x:GetFontString(), x:GetText()) > r-l+.05 then
            say(key, "button words clipped " .. name(x),stamp .. (" %.1f in %.1f"):format(TEXTWIDTH(x:GetFontString(),x:GetText()),r-l))
        end
        if key == "membernotes" and kind == "ScrollFrame" and not top then
            if t-b+.05 < FONTOF(G.noteText)[2]*1.2*3 then say(key, "note box shorter than three lines",stamp .. " height " .. (t-b)) end
        end
    end
    for _,x in ipairs({view:GetChildren()}) do add(x) end
    for _,x in ipairs({view:GetRegions()}) do add(x) end
    if key == "membernotes" then
        local scroll = G.noteText:GetParent()
        assert(positions[scroll] and positions[G.noteRef],"Member Notes foot is incomplete")
    end
    if previous then
        for w in pairs(previous) do if not positions[w] then say(key,"disappeared " .. name(w),stamp) end end
    elseif #foot > 0 then
        footers = footers+1
        scrolls = scrolls+#areas
    end
    for i,a in ipairs(foot) do
        for j=i+1,#foot do
            local b = foot[j]
            local dx,dy = math.min(a.r,b.r)-math.max(a.l,b.l),math.min(a.t,b.t)-math.max(a.b,b.b)
            if dx>.05 and dy>.05 then
                say(key, name(a.w) .. " overlaps " .. name(b.w), stamp .. (" by %.2f,%.2f"):format(dx,dy))
            end
        end
        for _,s in ipairs(areas) do
            if s.b < a.t-.05 and math.min(a.r,s.r) > math.max(a.l,s.l)+.05 then
                say(key,name(s.w) .. " covers " .. name(a.w),stamp .. " by " .. (a.t-s.b))
            end
        end
    end
    RCACHE = nil
    return positions
end
function AFTER(c,G,ns,pe,env)
    env.GetGuildInfo = function(unit) if unit == "player" then return "Undead Lords" end end
    env.IsInGuild = function() return true end
    env.game.inInstance,env.game.kind = false,nil
    if G.practiceShown and not G.practiceShown() then G.practiceSwitch() end
    local bl = env.SlashCmdList.UDLBLACKLEDGER
    math.randomseed(21)
    local keys = {}
    for key in pairs(pe.views) do if all or key == only then keys[#keys+1]=key end end
    table.sort(keys)
    assert(#keys>0,"screen key not found")
    for _,as in ipairs(ranks) do
        bl("practice reset")
        bl("practice " .. as)
        assert(G.practice.as.rankName:lower()==as,"rank not active")
        local ui = pe.db.ui
        for _,f in ipairs(ns.FEATURES) do
            if f.key~="stream" and f.key~="streamer" then ns.setFeature(ui,f.key,true) end
        end
        ns.setFeature(ui,"starter",false)
        ui.tourOffered,ui.tourDone,G.tour = true,true,nil
        G.tourDraw()
        G.trackerUi().trackersOff = true
        for _,size in ipairs(sizes) do
            for _,joined in ipairs({false,true}) do
                for _,scale in ipairs({.6,2}) do
                    cases = cases+1
                    local desc = as .. " size " .. size .. " joined " .. tostring(joined) .. " scale " .. scale
                    local start = os.clock()
                    ui.textSize,ui.scale = size,scale
                    ns.setFeature(ui,"merges",joined)
                    G.layout()
                    pe.refresh()
                    assert(ns.featureOn(ui,"merges") == joined)
                    assert(math.abs(env.UDLBlackLedgerFrame.kSetScale[1]-scale)<.001)
                    for _,key in ipairs(keys) do
                        G.openView(key)
                        if G.nav.view == key then
                            pages = pages+1
                            reached[key] = true
                            local view = pe.views[key]
                            local first = snapshot(view,key,desc .. " open",nil,G)
                            for i=1,25 do
                                pe.refresh()
                                assert(G.nav.view == key and not G.lookFailed and not next(G.netBad or {}),key .. " did not redraw")
                                snapshot(view,key,desc .. " redraw " .. i,first,G)
                                redraws = redraws+1
                            end
                        else redirects=redirects+1 end
                    end
                    print("Checked",desc,"seconds",os.clock()-start,"redraws",redraws)
                    io.flush()
                end
            end
        end
    end
    local total=0
    for _ in pairs(reached) do total=total+1 end
    for _,key in ipairs(keys) do if reached[key] then print("Covered",key) end end
    print("TOTAL",cases,"cases",total,"screens",pages,"opens",redraws,"redraws",footers,"feet",scrolls,"lists",redirects,"redirects",failures,"faults")
    if not rank and all then assert(total==#keys,"missed a screen") end
    assert(pages>0 and failures==0,"footer sweep failed")
    os.exit(0)
end
assert(loadfile("tests/addon/draw.lua"))("Rumor",nil,"","tests/addon/widths.lua","")
