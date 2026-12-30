-- A tracker hover should offer only text the player cannot already read.
local h=assert(io.open("tests/addon/panel.lua"))
local src=h:read("*a")
h:close()
src=src:sub(1,assert(src:find("local vigil, morth, rumor = newClient",1,true))-1)
local c=assert(loadstring(src.."return newClient('Rumor')"))()
local g=c.ns.panel
g.layoutOn=true
g.drawTracker("whispers")
local f=assert(g.trackerFrames.whispers)
local shown,lines
c.env.GameTooltip={
    SetOwner=function() end, SetText=function() end, Hide=function() end,
    Show=function() shown=true end,
    AddLine=function(_,text) lines[#lines+1]=text end,
}
local function value(v) return function() return v end end
local function line(text,wrap,count,limit,truncated)
    local fs={GetText=value(text),IsShown=value(true),GetWidth=value(120),
        GetUnboundedStringWidth=value(210),CanWordWrap=value(wrap),
        GetNumLines=value(count),GetMaxLines=value(limit)}
    if truncated~=nil then fs.IsTruncated=value(truncated) end
    return fs
end
local function hover(expected,...)
    shown,lines=false,{}
    f.lines={...}
    f.scripts.OnEnter(f)
    assert(shown==(expected~=nil) and #lines==(expected and 1 or 0) and lines[1]==expected,
        "Unexpected Whispers tooltip: "..table.concat(lines,", "))
    f.scripts.OnLeave(f)
end
for _,client in ipairs({true,false}) do
    local clipped
    if client then clipped=true end
    local full=line("Wrapped in full",true,2,3)
    if client then full.IsTruncated=value(false); full.GetMaxLines=value(2) end
    hover(nil,full)
    hover("One line",full,line("One line",false,1,0,clipped))
    hover("Last line",line("Last line",true,2,2,clipped),full)
end
hover(nil,line("Unlimited",true,3,0))
print("Whispers tracker hover passed with and without client truncation reporting")
