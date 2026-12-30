local addonName, ns = ...
setfenv(1, ns.panelEnv)

-- Observations only. A missing frame, unreadable coordinate or inactive variant
-- supplies no proof. Never click a control or include its text in a report.
local function visible(f)
    return f and f.IsVisible and f:IsVisible()
end
local function above(a,b)
    return a:GetBottom() >= b:GetTop() - .5
end
local function apart(a,b)
    return above(a,b) or above(b,a) or a:GetRight() <= b:GetLeft()+.5 or b:GetRight() <= a:GetLeft()+.5
end
local function fits(t)
    local label = t.GetFontString and t:GetFontString() or t
    if label.IsTruncated then
        local cut = label:IsTruncated()
        if cut ~= nil then return not cut end
    end
    local width = label:GetUnboundedStringWidth()
    if width and width > 0 then return width <= t:GetWidth()+.5 end
end
local function put(out,id,i,ok)
    if ok == nil then return end
    local row = out[id] or {}
    out[id] = row
    if row[i] ~= 2 then row[i] = ok and 1 or 2 end
end

local function floating(out)
    local f = G.spFrame
    if visible(f) and visible(f.listArea) and f.listBody:GetHeight()>f.listArea:GetHeight() then
        local cards=f.rows and f.rows[1] and visible(f.rows[1].head)
        put(out,1387,cards and 1 or 2,f:GetHeight()<=500 and visible(f.go)==true and visible(f.shut)==true and above(f.listArea,f.go)
            and above(f.listArea,f.shut) and f.shut:GetBottom()>=f:GetBottom() and apart(f.shut,f.go))
    end
    local positions = {}
    for key,t in pairs(G.trackerFrames or {}) do
        if visible(t) then
            local _,fontSize
            if visible(t.title) then _,fontSize=t.title:GetFont() end
            if fontSize and fontSize>=14 and visible(t.count) and not visible(t.badge) then
                put(out,1303,1,apart(t.title,t.count) and fits(t.title) and fits(t.count))
            end
            local s=db.ui.trackers and db.ui.trackers[key]
            local _,lineSize
            if key=="nearby" and t.lines and visible(t.lines[10]) then _,lineSize=t.lines[10]:GetFont() end
            if lineSize and lineSize>=14 and s and not s.shown and db.ui.nearNotice=="list" and visible(t.listArea) then
                put(out,1352,1,t:GetHeight()<=500)
                local area=t.listArea
                put(out,1352,2,t.lines[10]:GetBottom()>=area:GetBottom()-area:GetVerticalScrollRange()-.5)
            end
            if G.layoutOn and t.freeAt and t.freeAt.layout and not t.dragging then
                local col=t.freeAt[1]
                positions[col]=positions[col] or {}
                table.insert(positions[col],t)
            end
        end
    end
    for _,column in pairs(positions) do
        table.sort(column,function(a,b) return a.freeAt[2]>b.freeAt[2] end)
        for i=2,#column do
            local a,b=column[i-1],column[i]
            local distance=a.freeAt[2]-b.freeAt[2]-a:GetHeight()*a:GetScale()
            put(out,1420,1,math.abs(distance-8)<1)
        end
    end
end

local function page(key,size,out)
    local view=views[key]
    if key=="grounds" or key=="season" then
        -- Reached only after a successful draw and geometry reading.
        put(out,1488,key=="grounds" and 1 or 2,not (G.drawFaults and G.drawFaults[1]))
    end
    if key=="season" and visible(G.seasonName) and visible(G.seasonCount) then
        local a,b=G.seasonName,G.seasonCount
        if visible(a.label) and visible(b.label) then
            local function beside(x)
                return x.label:GetRight()<=x:GetLeft()+1 and math.abs(x.label:GetTop()-x:GetTop())<x:GetHeight()
            end
            put(out,1491,1,beside(a) and beside(b))
        end
        local list=_G.UDLBlackLedgerSeasonScroll
        if visible(list) then put(out,1491,2,above(list,a) and above(list,b)) end
    elseif key=="membernotes" then
        local editor=_G.UDLBlackLedgerCouncilNoteScroll
        if visible(editor) and visible(G.noteRef) then
            local _,height=G.noteText:GetFont()
            if height then put(out,1489,1,editor:GetHeight()>=3*height+8 and above(editor,G.noteRef)) end
            local label=G.noteRef.label
            if visible(label) then put(out,1489,2,apart(label,G.noteRef) and above(editor,label)) end
        end
    elseif key=="bounties" and visible(G.emptyState) then
        put(out,1496,1,not visible(G.bountyHeading))
        if visible(G.headerCaption) and visible(G.mainButton) then
            put(out,1496,2,apart(G.headerCaption,G.mainButton))
        end
    elseif key=="guildmap" and visible(view.share) then
        local list=_G.UDLBlackLedgerGuildMapScroll
        if visible(list) then
            for _,r in ipairs(G.mapDetails(nil,"rows") or {}) do
                if visible(r.text) and (r.text:GetText() or ""):find("Zone of the week",1,true) then
                    put(out,1493,1,above(view.share,list) and above(view.show,list))
                end
            end
            if visible(G.bfButton) then put(out,1493,2,above(list,G.bfButton)) end
        end
    elseif key=="worldpvp" then
        local list=_G.UDLBlackLedgerWorldPvpScroll
        if visible(list) and visible(G.kosAdd) and visible(G.wpAllTime) then
            put(out,1492,1,above(list,G.kosAdd) and above(list,G.wpAllTime))
            put(out,1492,2,apart(G.kosAdd,G.wpAllTime) and G.wpAllTime:GetBottom()>=view:GetBottom()-.5)
        end
        if size>=15 and view.mWanted then
            for _,r in ipairs(view.mWanted.rows) do
                local a,b=r.track,r.bounty
                if visible(a) and visible(b) then
                    put(out,1301,1,math.abs(a:GetWidth()-b:GetWidth())<1 and math.abs(a:GetHeight()-b:GetHeight())<1)
                    put(out,1301,2,fits(a) and fits(b))
                end
            end
        end
    elseif key=="calendar" then
        local box=G.guestName
        if visible(box) and box.udlHint then
            local empty=(box:GetText() or "")==""
            put(out,1460,empty and 1 or 2,box.udlHint:IsShown()==empty)
        end
        local line=G.heardText
        if size>=15 and visible(line) then
            put(out,1413,1,line:GetBottom()>=frame:GetBottom() and line:GetUnboundedStringWidth()<=line:GetWidth()+1)
        end
    elseif key=="roster" and visible(view.filter) and visible(G.rosterArea) and view.filter:GetText()=="Show: All" then
        put(out,1231,1,math.abs(view.filter:GetLeft()-view:GetLeft())<2)
        put(out,1231,2,apart(view.filter,G.rosterArea) and fits(view.filter))
    elseif key=="recruitment" and size==22 and visible(G.pvpPane) then
        local p=G.pvpPane
        if p.confirm and visible(p.line) and visible(p.add) and visible(p.cancel) then
            put(out,1405,1,apart(p.line,p.add) and apart(p.line,p.cancel) and apart(p.add,p.cancel) and fits(p.line))
            local row=G.talkPane.rows[1]
            if visible(row) then put(out,1405,2,above(p,row)) end
        end
    elseif key=="postevent" then
        for i,m in ipairs({G.dateMenu,G.placeMenu,G.timeMenu}) do
            if visible(m) and m.IsMouseEnabled then
                put(out,1229,i,m:IsMouseEnabled() and m:GetFrameLevel()>view:GetFrameLevel())
            end
        end
    elseif key=="lfg" and visible(G.needPane) then
        local p,list=G.needPane,_G.UDLBlackLedgerNeedScroll
        if visible(list) and visible(p.box) and visible(p.ask) then
            put(out,1230,1,above(list,p.box) and above(list,p.ask))
            if visible(G.lfgReady) then put(out,1230,2,p:IsMouseEnabled() and p:GetFrameLevel()>G.lfgReady:GetFrameLevel()) end
        end
    elseif key=="settings" then
        for _,s in ipairs(G.stVisible or {}) do
            if s.text=="Colors and shape" and visible(s.host) then
                for _,label in pairs(s.stNames or {}) do
                    if visible(label) and label:GetText()=="Corner size" then
                        put(out,1485,1,above(label,G.settingsScroll)==false and label:GetBottom()>=G.settingsScroll:GetBottom()
                            and label:GetTop()<=G.settingsScroll:GetTop())
                        local clear=true
                        for _,other in ipairs(G.settingSections) do
                            if other~=s and visible(other.host) and not apart(label,other.host) then clear=false end
                        end
                        put(out,1485,2,clear)
                    end
                end
            end
        end
    elseif key=="home" and size==22 then
        local tile=G.homeTiles and G.homeTiles[2]
        if visible(tile) and visible(tile.groups) then
            local link=tile.groups
            put(out,1390,db.ui.compact and 1 or 2,link:GetRight()<=tile:GetRight() and link:GetBottom()>tile:GetBottom()+20
                and link:GetLeft()>=tile:GetLeft()+10+tile.value:GetWidth())
            -- Removing a link after finishing needs a real transition.
        end
    end
end

function G.helperVisual(key,size)
    local out={}
    pcall(page,key,size,out)
    if G.helperLabels then pcall(G.helperLabels,key,size,out) end
    if key=="home" then
        pcall(floating,out)
        if G.featureOn("speedcheck") and G.speed.screen and G.speed.screen.byScreen then
            local s=G.speed.screen
            local samples={}
            for name,ms in pairs(s.byScreen) do
                samples[#samples+1]={key=name,name=G.titles[name] or name,ms=ms}
            end
            if #samples>=3 then
                table.sort(samples,function(a,b) return a.ms>b.ms or a.ms==b.ms and a.key<b.key end)
                local line=G.speedLines()[4] or ""
                put(out,1486,1,tonumber(line:match("Redraws: (%d+)"))==s.n)
                local from,ok=1,true
                for i=1,3 do
                    local _,stop=line:find(("%s %.1f ms"):format(samples[i].name,samples[i].ms),from,true)
                    if not stop then ok=false; break end
                    from=stop+1
                end
                put(out,1486,2,ok)
            end
        end
    end
    return out
end
