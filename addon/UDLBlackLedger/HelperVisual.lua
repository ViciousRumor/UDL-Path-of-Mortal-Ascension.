local addonName, ns = ...
setfenv(1, ns.panelEnv)

-- Observations only. A missing frame, unreadable coordinate or inactive variant
-- supplies no proof. Never click a control or include its text in a report.
local function known(value)
    return value~=nil and value~=-1
end
local function visible(f)
    local shown=f and f.IsVisible and f:IsVisible()
    if known(shown) then return shown end
end
local function above(a,b)
    return a:GetBottom() >= b:GetTop() - .5
end
local function apart(a,b)
    return above(a,b) or above(b,a) or a:GetRight() <= b:GetLeft()+.5 or b:GetRight() <= a:GetLeft()+.5
end
local function fits(t)
    local label = t.GetFontString and t:GetFontString() or t.label or t
    if label.IsTruncated then
        local cut = label:IsTruncated()
        if cut==-1 then return end
        if cut ~= nil then return not cut end
    end
    if not label.GetUnboundedStringWidth then return end
    local width = label:GetUnboundedStringWidth()
    local room=t:GetWidth()
    if width and width > 0 and room and room>0 then return width <= room+.5 end
end
local function put(out,id,i,ok)
    if ok == nil then return end
    local row = out[id] or {}
    out[id] = row
    if row[i] ~= 2 then row[i] = ok and 1 or 2 end
end

local function floating(out)
    local f = G.spFrame
    if visible(f) and visible(f.listArea) and f.listBody and known(f.listArea:GetHeight())
        and f.listBody:GetHeight()>f.listArea:GetHeight() and known(f:GetHeight())
        and known(visible(f.go)) and known(visible(f.shut)) then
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
                local height=t:GetHeight()
                if known(height) then put(out,1352,1,height<=500) end
                local area=t.listArea
                local range=area:GetVerticalScrollRange()
                if known(range) then put(out,1352,2,t.lines[10]:GetBottom()>=area:GetBottom()-range-.5) end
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

local function onTop(menu,base)
    local enabled,level,behind=menu:IsMouseEnabled(),menu:GetFrameLevel(),base:GetFrameLevel()
    if known(enabled) and known(level) and known(behind) then return enabled and level>behind end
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
            if known(height) and known(editor:GetHeight()) then put(out,1489,1,editor:GetHeight()>=3*height+8 and above(editor,G.noteRef)) end
            local label=G.noteRef.label
            if visible(label) then put(out,1489,2,apart(label,G.noteRef) and above(editor,label)) end
        end
    elseif key=="bounties" and visible(G.emptyState) then
        local heading=visible(G.bountyHeading)
        if known(heading) then put(out,1496,1,not heading) end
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
                    local aw,bw,ah,bh=a:GetWidth(),b:GetWidth(),a:GetHeight(),b:GetHeight()
                    if known(aw) and known(bw) and known(ah) and known(bh) then
                        put(out,1301,1,math.abs(aw-bw)<1 and math.abs(ah-bh)<1)
                    end
                    put(out,1301,2,fits(a) and fits(b))
                end
            end
        end
    elseif key=="calendar" then
        local box=G.guestName
        if visible(box) and box.udlHint then
            local text,shown=box:GetText(),box.udlHint:IsShown()
            if type(text)=="string" and known(shown) then
                local empty=text==""
                put(out,1460,empty and 1 or 2,shown==empty)
            end
        end
        local line=G.heardText
        if size>=15 and visible(line) then
            local width,room=line:GetUnboundedStringWidth(),line:GetWidth()
            if known(width) and known(room) then put(out,1413,1,line:GetBottom()>=frame:GetBottom() and width<=room+1) end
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
                put(out,1229,i,onTop(m,view))
            end
        end
    elseif key=="lfg" and visible(G.needPane) then
        local p,list=G.needPane,_G.UDLBlackLedgerNeedScroll
        if visible(list) and visible(p.box) and visible(p.ask) then
            put(out,1230,1,above(list,p.box) and above(list,p.ask))
            if visible(G.lfgReady) then put(out,1230,2,onTop(p,G.lfgReady)) end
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
        if visible(tile) then
            local val = tile.value and tile.value.GetText and tile.value:GetText()
            local done, total
            if not (issecretvalue and issecretvalue(val)) and (not G.readable or G.readable(val)) and type(val) == "string" then
                done, total = val:match("^(%d+) of (%d+) done$")
            end
            done, total = tonumber(done), tonumber(total)
            if visible(tile.groups) then
                local link=tile.groups
                put(out,1390,db.ui.compact and 1 or 2,link:GetRight()<=tile:GetRight() and link:GetBottom()>tile:GetBottom()+20
                    and link:GetLeft()>=tile:GetLeft()+10+tile.value:GetWidth())
                if done and total and total > 0 and done >= total then put(out, 1390, 3, false) end
            elseif done and total and total > 0 and done >= total then
                put(out, 1390, 3, true)
            end
        end
    end
end

function G.helperVisual(key,size)
    local out={}
    pcall(page,key,size,out)
    if key=="quests" and G.helperJournal then pcall(G.helperJournal,out) end
    if G.helperLabels then pcall(G.helperLabels,key,size,out) end
    if key=="home" then
        pcall(floating,out)
        if G.featureOn("speedcheck") and G.speed and G.speed.screen and G.speed.screen.byScreen then
            local s=G.speed.screen
            local samples,complete={},true
            for name,ms in pairs(s.byScreen) do
                if type(ms)~="number" or ms<0 then complete=false end
                samples[#samples+1]={key=name,name=G.titles[name] or name,ms=ms}
            end
            if #samples>=3 then
                local lines=G.speedLines and G.speedLines()
                local line=type(lines)=="table" and lines[4]
                if type(line)~="string" then return out end
                local count=tonumber(line:match("Redraws: (%d+)"))
                if count and known(s.n) then put(out,1486,1,count==s.n) end
                if not complete or not line:find("Slowest screens: .+") then return out end
                table.sort(samples,function(a,b) return a.ms>b.ms or a.ms==b.ms and a.key<b.key end)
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
