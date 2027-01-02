local addon,H=...
local boot=CreateFrame("Frame")
H.boot=boot
_G.UDLBlackLedgerTestReceiver=function(read)
    H.read=read
    _G.UDLBlackLedgerTestReceiver=nil
end

-- This optional window owns only its own controls and numbered report.
local root="Interface\\AddOns\\UDLBlackLedger\\"
local media=root.."Media\\"
local ink,gold,muted,green,red={.91,.85,.76},{.85,.77,.66},{.77,.70,.60},{.49,.89,.47},{1,.51,.43}
local edge,ground,panel,control,crimson={.51,.38,.24},{.051,.047,.043},{.11,.098,.086},{.145,.129,.11},{.42,.012,.004}
local window,box,copyBox,progress,faults,highlight,dot
local labels,buttons,nt,nb={},{},0,0
local home,places,codes,question,results,finish,send,scan,group
local place,copy,part,questionID,questionOpenedAt,pendingScan
local function combat() return H.fighting or InCombatLockdown() end
local function live()
    if not H.read then return false end
    local ok,rank=pcall(H.read,"profile")
    return ok and rank~=nil
end
local function addonLoaded(name)
    if not name then return true end
    local fn=C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if fn then
        local ok,loaded=pcall(fn,name)
        if ok and loaded then return true end
        if name=="AtlasLoot" then
            local ok2,loaded2=pcall(fn,"AtlasLootClassic")
            if ok2 and loaded2 then return true end
        end
    end
    if _G[name]~=nil then return true end
    if name=="Questie" and _G.QuestieLoader~=nil then return true end
    return false
end
local function interrupt(reason)
    if H.running then H.interruptScan(reason) end
end
local function stale()
    if H.notes[13]=="1" then H.note(13,2) end
end
local function at(t,x,y,w,h)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT",x,-y)
    t:SetSize(w,h)
end
local function image(parent,layer,path)
    local t=parent:CreateTexture(nil,layer)
    t:SetTexture(media..path)
    return t
end
local function solid(parent,layer,x,y,w,h,c)
    local t=parent:CreateTexture(nil,layer)
    t:SetColorTexture(c[1],c[2],c[3],1)
    at(t,x,y,w,h)
    return t
end
local function emblem(parent,x,y,w)
    local t=image(parent,"ARTWORK","Modern\\Emblem128")
    at(t,x,y,w,w)
end

-- Nine slices keep the Ledger corners round as the card grows.
local function round(frame,r,c,host)
    local side={0,.25,.75,1}
    for _,art in ipairs({"Fill","Edge"}) do
        for i=1,3 do
            for j=1,3 do
                local t=(host or frame):CreateTexture(nil,"BACKGROUND",nil,(host and 2 or 0)+(art=="Fill" and 0 or 1))
                t:SetTexture(media.."Skin\\"..art)
                t:SetTexCoord(side[i],side[i+1],side[j],side[j+1])
                t:SetVertexColor(unpack(art=="Fill" and c or edge))
                local a=i==3 and "RIGHT" or "LEFT"
                local v=j==3 and "BOTTOM" or "TOP"
                t:SetPoint(v..a,frame,v..a,i==2 and r or 0,j==2 and -r or 0)
                if i==2 then t:SetPoint(v.."RIGHT",frame,v.."RIGHT",-r,j==2 and -r or 0)
                else t:SetWidth(r) end
                if j==2 then t:SetPoint("BOTTOM"..a,frame,"BOTTOM"..a,i==2 and r or 0,r)
                else t:SetHeight(r) end
            end
        end
    end
end
local function words(parent)
    return parent:CreateFontString(nil,"OVERLAY","UDLFontHighlight")
end
local function write(t,s,w,h,size,c,align,head)
    local file=head and "Metamorphous-Regular" or "AlegreyaSans-Medium"
    t:SetJustifyH(align or "LEFT")
    t:SetJustifyV("MIDDLE")
    t:SetTextColor(unpack(c or ink))
    t:SetWordWrap(true)
    t:SetNonSpaceWrap(true)
    t:SetFont(root.."Fonts\\"..file..".ttf",size,"")
    t:SetText(s)
    while size>10 and ((tonumber((t:GetStringHeight())) or 0)>h or
        (h<2*size and (tonumber((t:GetUnboundedStringWidth())) or 0)>w)) do
        size=size-1
        t:SetFont(root.."Fonts\\"..file..".ttf",size,"")
    end
    t:Show()
    return t
end
local function text(x,y,w,h,s,size,c,align,head)
    nt=nt+1
    local t=labels[nt] or words(window)
    labels[nt]=t
    at(t,x,y,w,h)
    return write(t,s,w,h,size or 16,c,align,head)
end
-- Stretch only the middle of the Ledger tab art, never the corners.
local function face(b,layer,art)
    if b.closeMark then
        local t=image(b,layer,art=="Tab" and "Modern\\Round" or "Modern\\RoundEdge")
        t:SetAllPoints(b)
        return {t}
    end
    local pieces={}
    for i=1,3 do
        local t=image(b,layer,"Modern\\"..art)
        if i==2 then
            t:SetPoint("TOPLEFT",b,"TOPLEFT",12,0)
            t:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-12,0)
            t:SetTexCoord(.48,.52,0,1)
        else
            local side=i==1 and "LEFT" or "RIGHT"
            t:SetPoint("TOP"..side)
            t:SetPoint("BOTTOM"..side)
            t:SetWidth(12)
            t:SetTexCoord(i==1 and 0 or .5,i==1 and .5 or 1,0,1)
        end
        pieces[i]=t
    end
    return pieces
end
local function tint(pieces,c)
    for _,t in ipairs(pieces) do t:SetVertexColor(unpack(c)) end
end
local function button(x,y,w,h,s,fn,primary)
    nb=nb+1
    local b=buttons[nb]
    if not b then
        b=CreateFrame("Button",nil,window)
        buttons[nb]=b
        b.udlSkinned=true
        b.closeMark=s=="X"
        b.fill=face(b,"BACKGROUND","Tab")
        b.rim=face(b,"BORDER","TabEdge")
        b.label=words(b)
        b.label:SetPoint("CENTER")
        b:SetScript("OnEnter",function(self) tint(self.rim,gold) end)
        b:SetScript("OnLeave",function(self) tint(self.rim,edge) end)
    end
    at(b,x,y,w,h)
    b.caption=s
    b.label:SetSize(w-10,h-4)
    write(b.label,s,w-10,h-4,16,ink,"CENTER")
    tint(b.fill,primary and crimson or control)
    tint(b.rim,edge)
    b:SetScript("OnClick",function()
        if window:IsShown() and not combat() then fn() end
    end)
    b:Show()
    return b
end
local function line(y,links,first,x,w)
    x,w=x or 20,w or 600
    local cell=(w+9)/#links
    for i,v in ipairs(links) do button(x+(i-1)*cell,y,cell-9,38,v[1],v[2],first and i==1) end
end
local function position()
    local x,y=(H.notes[11] or ""):match("^([%-0-9]+),([%-0-9]+)$")
    window:ClearAllPoints()
    window:SetPoint("CENTER",UIParent,"CENTER",tonumber(x) or 0,tonumber(y) or 0)
end
local function forget()
    copy=nil
    copyBox:SetText("")
    copyBox:ClearFocus()
    copyBox:Hide()
end
local function setup()
    if window then return end
    window=CreateFrame("Frame","UDLBlackLedgerTestWindow",UIParent)
    H.window=window
    window:Hide()
    window:SetSize(640,540)
    position()
    window:SetFrameStrata("DIALOG")
    window:SetClampedToScreen(true)
    window:EnableMouse(true)
    window:SetMovable(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart",window.StartMoving)
    window:SetScript("OnDragStop",function(self)
        self:StopMovingOrSizing()
        local x,y=self:GetCenter()
        local px,py=UIParent:GetCenter()
        if x and px then
            local ratio=self:GetEffectiveScale()/UIParent:GetEffectiveScale()
            H.note(11,x-px/ratio,y-py/ratio)
            position()
        end
    end)
    window:SetScript("OnHide",function()
        forget()
        for _,b in ipairs(buttons) do b:SetScript("OnClick",nil) end
    end)
    UISpecialFrames[#UISpecialFrames+1]="UDLBlackLedgerTestWindow"
    round(window,16,ground)
    local wash=image(window,"BORDER","Modern\\Top")
    at(wash,12,2,616,98)
    emblem(window,20,13,42)
    local badge=CreateFrame("Frame",nil,window)
    at(badge,431,18,142,32)
    tint(face(badge,"BACKGROUND","Tab"),panel)
    tint(face(badge,"BORDER","TabEdge"),edge)
    dot=image(badge,"ARTWORK","Modern\\Round")
    at(dot,10,11,10,10)
    badge.words=words(badge)
    at(badge.words,22,2,115,28)
    window.badge=badge
    local rule=image(window,"ARTWORK","Modern\\Rule")
    at(rule,20,67,600,1)
    rule:SetVertexColor(unpack(gold))
    box=window:CreateTexture(nil,"BACKGROUND")
    round(box,9,panel,window)
    highlight=solid(window,"ARTWORK",29,117,582,49,{.225,.073,.057})
    solid(window,"ARTWORK",20,460,600,6,{.21,.16,.125})
    progress=solid(window,"OVERLAY",20,460,1,6,{.72,.54,.34})
    faults=solid(window,"OVERLAY",20,460,1,6,red)
    copyBox=CreateFrame("EditBox",nil,window,"InputBoxTemplate")
    at(copyBox,49,272,535,30)
    copyBox:SetAutoFocus(false)
    copyBox:SetScript("OnEscapePressed",function() window:Hide() end)
    copyBox:Hide()
end

local function resize()
    local w,h=UIParent:GetWidth(),UIParent:GetHeight()
    if w and h and w>0 and h>0 then window:SetScale(math.min(1,w/660,h/560)) end
end
local function close() window:Hide() end
local function stepDone(entry)
    for _,p in ipairs(entry.parts) do
        if H.verdict(p[1])==3 then return false end
    end
    return true
end
local function stepDefer(entry)
    local kind
    for _,p in ipairs(entry.parts) do
        local s=H.steps[p[1]] and H.steps[p[1]][1]
        if s and s.judge==2 and s.answer==3 then
            if s.reason==8 then kind=8 elseif not kind then kind=7 end
        end
    end
    return kind
end
local function queue(forCount)
    local open,ready,later,unsure=0,{},{},{}
    for idx,entry in ipairs(H.checklist) do
        if not stepDone(entry) then
            open=open+1
            if H.stepEligible(entry,place,forCount) then
                local defer=stepDefer(entry)
                local list=not defer and ready or defer==8 and later or unsure
                list[#list+1]=idx
            end
        end
    end
    for _,idx in ipairs(later) do ready[#ready+1]=idx end
    for _,idx in ipairs(unsure) do ready[#ready+1]=idx end
    return open,ready
end
local function first()
    if not H.code then return codes() end
    local _,ready=queue()
    if not ready[1] then return home("No questions here. Play on or choose another place.") end
    question(ready[1],nil,ready)
end
local function page(name,hint,tall)
    H.page=name
    questionID=nil
    if name~="question" and name~="reason" then questionOpenedAt=nil end
    if name~="copy" then forget() end
    for _,t in ipairs(labels) do t:Hide() end
    for _,b in ipairs(buttons) do b:Hide(); b:SetScript("OnClick",nil) end
    nt,nb=0,0
    at(box,20,105,600,tall or 248)
    highlight:Hide()
    text(74,10,300,30,"Test Helper",22,gold,nil,true)
    text(74,39,300,19,H.code and "Tester "..H.code or "Choose a tester code",14,muted)
    dot:SetVertexColor(unpack(H.recording and red or muted))
    write(window.badge.words,H.recording and "Recording" or "Not recording",115,28,16,gold,"CENTER")
    button(586,17,32,32,"X",close)
    local subtitle=text(20,72,600,29,hint or "",15,gold)
    local ok=H.code and not H.invalid
    local open=not H.invalid and queue() or 0
    local problems=ok and H.problemCount() or 0
    local done,bad,total=0,0,0
    if ok then
        for id in pairs(H.stepOf) do
            total=total+1
            local v=H.verdict(id)
            if v==1 then done=done+1 elseif v==2 then bad=bad+1 end
        end
    end
    local width=600/math.max(1,total)
    progress:SetWidth(math.max(1,width*done)); progress:SetShown(done>0)
    at(faults,20+width*done,460,math.max(1,width*bad),6); faults:SetShown(bad>0)
    if ok and not H.running then
        button(20,480,125,36,"Needs you "..open,first)
        button(421,480,107,36,"My results",results)
        button(538,480,82,36,"Finish",finish)
    else
        text(20,480,125,36,"Needs you "..open,15,muted)
        text(421,480,199,36,"My results       Finish",15,muted,"RIGHT")
    end
    text(157,480,148,36,"Problems "..problems,16,problems>0 and red or gold)
    return subtitle
end
local function card(title,body)
    text(39,121,562,36,title,21,gold)
    return text(39,166,562,162,body,16,ink)
end
local function warning(msg)
    page("message","Test Helper")
    card("Not tested yet",msg)
    line(405,{{"Back",home}})
end

codes=function()
    page("codes","Choose the code the owner gave you.")
    text(40,121,560,40,"Use a different code on each account.",19,gold)
    for i=1,9 do
        local code="T"..i
        button(42+((i-1)%3)*189,173+math.floor((i-1)/3)*52,177,40,code,function()
            local function set()
                if H.code~=code then
                    H.group(false)
                    H.code=code
                    stale()
                    H.snapshot()
                end
                home()
            end
            if not H.code or H.code==code then return set() end
            page("confirm","Changing tester codes")
            card("Change "..H.code.." to "..code.."?","This will label all your results with the new tester code.")
            line(405,{{"Change code",set},{"Cancel",home}},true)
        end)
    end
    line(405,{{"Back",home}})
end
places=function()
    page("places","Show only questions you can answer here.")
    text(40,129,560,40,"Choose a place",21,gold)
    for i,s in ipairs(H.places) do
        button(40+((i-1)%2)*285,181+math.floor((i-1)/2)*50,275,38,s,function()
            place=i
            H.chosenPlace=i
            first()
        end)
    end
    line(405,{{"Use my location",function() place=nil; H.chosenPlace=nil; first() end},{"Back",home}})
end
local function start()
    if not live() then return warning("Load the Ledger and leave practice before recording.") end
    pendingScan=nil
    stale()
    H.record(true)
    home()
end
home=function(message)
    if H.invalid then
        page("invalid","The previous report could not be verified.")
        card("Keep your file","Your previous results are safe. Give the file to the owner before testing again.")
        return
    end
    if not live() then return warning("Load The Black Ledger 0.290.0 and leave practice before testing.") end
    local summary=H.scanSummary()
    local scanned=summary and summary.interrupted==0 and summary.attempts>0
    local current=not H.code and 1 or H.recording and 4 or not scanned and 2 or 3
    local help=H.notes[13]=="2" and "The file sent before is out of date. Finish again when you are ready."
    page("home",message or help or "Welcome back. Nothing here changes your guild's records.",238)
    text(39,115,300,24,"DO THESE IN ORDER",14,muted)
    if H.code and not H.recording then button(470,112,134,28,"Change code",codes) end
    local rows={
        "Pick the tester code the owner gave you."..(H.code and "   "..H.code or ""),
        "Scan the screens."..(scanned and "" or "   Allow a few minutes."),
        "Start recording, then just play. Questions wait until combat ends.",
        "Press Finish and send one file."
    }
    for i,s in ipairs(rows) do
        local y=147+(i-1)*46
        if current==i then at(highlight,29,y,582,44); highlight:Show() end
        local done=i==1 and H.code or i==2 and scanned or i==3 and H.recording
        text(42,y,49,44,done and "Done" or tostring(i),15,done and green or gold,"CENTER")
        text(99,y,490,44,s,16,current==i and ink or muted)
    end
    text(20,352,600,43,H.code and "Press Needs you for checks that need your eyes, ears or hands." or "The helper checks what it can. It only asks for your eyes, ears or hands.",16,muted)
    local label=({"Pick your code","Scan the screens","Start recording","Finish"})[current]
    local action=({codes,scan,start,finish})[current]
    line(405,{{label,action},{"Choose a place",places}},true)
end

local function canAsk(idx)
    local entry=H.checklist[idx]
    return H.code and not H.running and not combat() and entry and H.stepEligible(entry,place) and live()
end
local function recordHuman(id,answer,reason)
    local existing=H.steps[id]
    if existing and next(existing) then
        local _,first=next(existing)
        local onlyWaiting=first and first.total==1 and first.index==1 and first.judge==2 and first.answer==3
        if not onlyWaiting or (answer==3 and first.reason==reason) then
            if answer==3 and onlyWaiting and first.reason==reason then return end
            H.retry(id)
        end
    end
    H.step(id,1,2,answer,reason or 0,1)
end
question=function(idx,feedback,roundSteps)
    if not canAsk(idx) then return home("That step is not available here.") end
    local prev=questionID
    local entry=H.checklist[idx]
    local _,ready=queue()
    local here=H.places[place] or H.places[H.actualPlace()] or "Here"
    roundSteps=roundSteps or ready
    local function cooling()
        return GetTime and questionOpenedAt and GetTime()-questionOpenedAt<0.4
    end
    local function another()
        local seen=false
        for _,k in ipairs(roundSteps) do
            if seen and canAsk(k) and not stepDone(H.checklist[k]) then return question(k,nil,roundSteps) end
            if k==idx then seen=true end
        end
        home("This round is complete. Press Needs you to revisit open steps.")
    end
    local function markWorks()
        if cooling() then return end
        if not canAsk(idx) then return home("Your place changed. Try this again when you return.") end
        for _,p in ipairs(entry.parts) do
            if not p.addon or addonLoaded(p.addon) then
                local id=p[1]
                local v=H.verdict(id)
                if v~=1 and v~=2 then recordHuman(id,1,0) end
            end
        end
        another()
    end
    local function defer(reason)
        if cooling() then return end
        if not canAsk(idx) then return home("Your place changed. Try this again when you return.") end
        for _,p in ipairs(entry.parts) do
            if H.verdict(p[1])==3 then
                recordHuman(p[1],3,reason)
                break
            end
        end
        another()
    end
    local function pickPart(pageNum)
        if not canAsk(idx) then return home() end
        local parts=entry.parts
        local perPage=8
        local pages=math.max(1,math.ceil(#parts/perPage))
        pageNum=math.max(1,math.min(pageNum or 1,pages))
        local head="Step "..entry.key.."   /   "..here..(pages>1 and ("   /   Page "..pageNum.." of "..pages) or "")
        page("reason",head,286)
        questionID=idx
        text(39,115,540,22,"WHAT DID NOT WORK?",14,muted)
        text(39,138,540,32,entry.key.."  "..entry.title,19,gold)
        local start=(pageNum-1)*perPage+1
        local finishAt=math.min(#parts,start+perPage-1)
        for i=start,finishAt do
            local slot=i-start
            local partId,partText=parts[i][1],parts[i][2]
            local col,rowNum=slot%2,math.floor(slot/2)
            button(39+col*285,178+rowNum*46,276,38,partText,function()
                if not canAsk(idx) then return home("Your place changed. Try this again when you return.") end
                recordHuman(partId,2,0)
                question(idx,"Marked problem: "..partText,roundSteps)
            end)
        end
        local nav={}
        if pageNum>1 then nav[#nav+1]={"Previous",function() pickPart(pageNum-1) end} end
        if pageNum<pages then nav[#nav+1]={"Next",function() pickPart(pageNum+1) end} end
        nav[#nav+1]={"Back",function() question(idx,nil,roundSteps) end}
        line(405,nav)
    end
    local subtitle=page("question",here.."   /   "..#ready.." waiting here",282)
    questionID=idx
    if prev and idx~=prev then questionOpenedAt=GetTime and GetTime() or 0 end
    local nparts=#entry.parts
    text(38,113,557,22,"STEP "..entry.key.."   /   "..H.places[entry.place].."   /   "..nparts..(nparts==1 and " check" or " checks"),13,muted)
    text(38,136,557,30,entry.title,20,gold)
    text(38,170,560,20,"What to do:",14,gold)
    text(38,190,560,94,entry.doText,15,ink)
    text(38,288,560,20,"What to see or hear:",14,gold)
    text(38,308,entry.show and 435 or 560,76,entry.seeText,15,ink)
    if entry.show then
        button(494,344,116,37,"Show it",function()
            if canAsk(idx) then H.showIt(entry.show,function(msg) question(idx,msg,roundSteps) end) end
        end)
    end
    if feedback then write(subtitle,feedback,600,29,14,gold) end
    line(405,{{"Works",markWorks},{"Problem",function() pickPart(1) end},{"Not sure",function() defer(7) end},{"Later",function() defer(8) end}},true)
end

scan=function()
    if H.recording then
        pendingScan=true
        return warning("Finish recording first. Then choose Keep testing to scan.")
    end
    pendingScan=nil
    if not live() then return warning("Load the Ledger and leave practice before scanning.") end
    stale()
    local progressText
    local function scanning()
        page("scan","Checking screens. You can close this window while the scan runs.")
        progressText=card("Scan the screens",H.scanMessage or "Starting the scan.")
        line(405,{{"Stop",function() interrupt(4); home("Scan stopped. Try again when you are ready.") end}})
    end
    if H.running then return scanning() end
    H.scanMessage=nil
    H.inspect(true,function(msg)
        H.scanMessage=msg
        if not window:IsShown() or combat() then return end
        if not H.running then home(msg)
        elseif H.page=="scan" and progressText then progressText:SetText(msg)
        else scanning() end
    end)
    if H.running and not progressText then scanning() end
end

local function test(r)
    if r.action=="question" then
        local idx=H.stepOf[r.id]
        if not idx or not canAsk(idx) then return home("This step needs a different place. Choose a place when you get there.") end
        for _,step in pairs(H.steps[r.id] or {}) do
            if step.answer~=3 then
                if not H.retry(r.id) then return warning("Results full. Finish and send your file.") end
                break
            end
        end
        return question(idx)
    end
    if r.action=="reload" then
        local idx=H.stepOf[r.id]
        if not idx or not canAsk(idx) then return home("This step needs a different place. Choose a place when you get there.") end
        if not H.retry(r.id) then return warning("Results full. Finish and send your file.") end
        return question(idx)
    end
    if r.action=="scan" then return scan() end
    if r.action=="read" then
        if not live() then return warning("Leave practice first.") end
        if not H.retry(r.id) then return warning("Results full. Finish and send your file.") end
        local ok,value=pcall(H.readLine,r.id)
        if not ok or not value then return warning("No reading yet. Try again after the activity.") end
        return results()
    end
    if r.action=="record" or r.action=="group" then
        if not H.recording then return start() end
        return home("Recording. Waiting for "..(H.waitFor[r.id] or "the next opportunity")..".")
    end
    warning("The helper cannot read this yet. No answer is needed.")
end

local function row(r,y,onBack)
    local w=r.action and 520 or 560
    text(39,y,262,34,r.title,15)
    text(307,y,w-268,34,r.status,14,H.verdict(r.id)==1 and green or muted,"RIGHT")
    if r.action then
        button(570,y+2,32,30,"+",function()
            page("detail","My results")
            card(r.title,r.status..(H.waitFor[r.id] and "\n\nWaiting for "..H.waitFor[r.id] or ""))
            line(405,{{"Test it again",function() test(r) end},{"Back",onBack or results}},true)
        end)
    end
end
results=function(index,startAt,details)
    local model=H.review(place)
    local problems,rows=model.problems,model.rows
    local n,count=#problems,#rows
    local i=math.min(index or 1,n)
    local p=problems[i]
    local offset=startAt or 1
    if count>0 and offset>count then offset=1 end
    local function backHere() results(index,startAt) end
    local function backProblem() results(i) end
    local function how() send(false) end
    local function more() results(i,offset+7<=count and offset+7 or 1) end
    if details then
        page("summary","My results   /   Scan details",286)
        for j,s in ipairs(model.counts) do text(39,113+22*(j-1),564,22,s,15) end
        line(405,{{"Back",backHere},{"How do I send it?",how}})
    elseif p and not startAt then
        page("results","My results   /   Problem "..i.." of "..#problems,302)
        text(38,112,562,29,p.title,19,gold)
        text(38,141,562,22,p.where,14,muted)
        for j,k in ipairs({"expected","saw","said","next","retest"}) do
            local y=164+(j-1)*24
            text(38,y,95,24,({"Should be","Helper saw","You said","Try next","Retest"})[j],14,muted)
            text(136,y,466,24,p[k] or "",15,k=="retest" and p.workedAgain and green or ink)
        end
        line(290,{{"Test it again",function() test(p) end},{"Next problem",function() results(i%n+1) end}},true,39,562)
        for j=1,2 do if rows[j] then row(rows[j],331+34*(j-1),backProblem) end end
        line(412,{{"Other checks",function() results(i,1) end},{"Scan details",function() results(i,nil,true) end},{"How do I send it?",how},{"Back",home}})
    else
        local span=count==0 and "0 of 0" or (offset.." to "..math.min(offset+6,count).." of "..count)
        page("results","My results   /   Other checks   "..span,287)
        if count==0 then
            text(39,130,562,40,"No other checks right now.",16,muted)
        else
            for j=0,6 do if rows[offset+j] then row(rows[offset+j],117+37*j,backHere) end end
        end
        local nav={}
        if count>7 then nav[#nav+1]={"More checks",more} end
        nav[#nav+1]={"Scan details",function() results(index,startAt,true) end}
        nav[#nav+1]={"How do I send it?",how}
        nav[#nav+1]={"Back",p and backProblem or home}
        line(405,nav)
    end
end

local function showPart()
    if H.recording then
        interrupt(4)
        H.record(false)
        H.group(false)
    end
    if not copy then
        copy=H.save()
        part=1
        if not copy then return warning("Saving failed. Keep the previous file.") end
    end
    H.reportReady=true
    local n=math.ceil(#copy/3500)
    page("copy","Copy as text   /   Part "..part.." of "..n)
    text(40,132,560,36,"Part "..part.." of "..n,21,gold)
    text(40,178,560,85,"Press Ctrl+C. Paste the selected part into a private message to the guild's owner. Send each part in order, including its number.",17)
    copyBox:Show()
    copyBox:SetText(("BLT %d/%d "):format(part,n)..copy:sub(3500*(part-1)+1,3500*part))
    copyBox:SetFocus()
    copyBox:HighlightText()
    line(405,{{"Previous",function() part=math.max(1,part-1); showPart() end},{"Next",function() part=math.min(n,part+1); showPart() end},{"Back",function() send(false,true) end}})
end
local function saveReload()
    H.note(12,1)
    if not H.save() then
        H.notes[12]=nil
        return warning("Saving failed. Keep the previous file.")
    end
    H.reportReady=true
    pendingScan=nil
    local fn=ReloadUI or (C_UI and C_UI.Reload)
    if fn then pcall(fn) end
    -- A rejected protected call can also return without raising an error.
    page("reload","Reload the interface")
    card("Type /reload","If the game did not reload, type /reload in chat. Your sending instructions will open after the reload.")
end
send=function(saved,fromCopy)
    local message=saved and "Your results are saved." or "How do I send it?"
    if fromCopy then message="If you sent all the text parts, press I sent it."
    elseif H.notes[13]=="2" then message="The file sent before is out of date. Finish and reload before sending again." end
    page("send",message,288)
    local lines={
        saved and "Your results are saved. You can log out now." or "Press Finish, then Save and reload before sending the file.",
        "In Battle.net pick the game, open the gear menu, Show in Explorer.",
        "Open _forever_, WTF, Account, the folder with your account, SavedVariables.",
        "Send UDLBlackLedgerTest.lua to the guild's owner in a private message. Not in a public channel.",
        "Never send UDLBlackLedger.lua. The names look alike. Send only the one that ends in Test.lua."
    }
    for i,s in ipairs(lines) do
        local y=117+(i-1)*52
        text(36,y,24,51,i..".",16,gold)
        text(64,y,530,51,s,16,i==5 and red or ink)
    end
    line(405,{{"I sent it",function()
        if H.recording or not H.reportReady or (H.notes[13]=="2" and not fromCopy) then return finish() end
        H.note(13,1)
        if not H.save() then return warning("The file was kept. The helper could not save this change.") end
        close()
    end},{"Show this again later",function()
        H.note(12,1)
        close()
    end},{"I cannot find the file",showPart}},true)
end
finish=function()
    interrupt(4)
    H.record(false)
    H.group(false)
    local s,why=H.save()
    if not s then return warning(why or "Saving failed. Keep your previous report.") end
    page("finish","Results collected. Recording has stopped.")
    text(37,117,563,27,"TWO THINGS LEFT",14,muted)
    text(37,148,563,47,"1.  Press Save and reload so the game writes your file.",17)
    text(37,198,563,36,"2.  Send the guild's owner this one file.",17)
    text(61,234,524,36,"UDLBlackLedgerTest.lua",21,gold)
    text(61,270,524,28,"In _forever_, WTF, Account, your account, SavedVariables.",15,muted)
    text(37,302,563,42,"Never send UDLBlackLedger.lua. It holds private records.",16,red)
    local function keepTesting()
        local runScan=pendingScan
        pendingScan=nil
        if runScan then return scan() end
        home()
    end
    line(405,{{"Save and reload",saveReload},{"Copy as text instead",showPart},{"Keep testing",keepTesting}},true)
end
group=function()
    page("group","With a guildmate")
    card("Compare practice records",H.groupText or "Use different tester codes. Press Start on both copies in the same guild. Only numbered practice records are sent.")
    line(405,{{"Start",function() H.group(true); group() end},{"Refresh",group},{"Stop",function() H.group(false); H.groupText=nil; home() end},{"Back",home}})
end

local function marker()
    if not H.recording then return end
    local bar=H.combatBar
    if not bar then
        bar=CreateFrame("Frame",nil,UIParent)
        H.combatBar=bar
        bar:SetSize(398,45)
        bar:SetPoint("TOP",UIParent,"TOP",0,-32)
        round(bar,14,ground)
        emblem(bar,10,6,32)
        bar.words=words(bar)
        at(bar.words,50,4,340,37)
    end
    local _,waiting=queue(true)
    local suffix=#waiting==1 and " question" or " questions"
    write(bar.words,"Recording    "..#waiting..suffix.." waiting until combat ends",340,37,16,gold)
    bar:Show()
end
local function afterReload()
    if H.handoff and not H.invalid and not combat() then
        H.handoff=nil
        setup()
        resize()
        window:Show()
        send(true)
        return true
    end
end
SLASH_UDLBLTEST1="/bltest"
SlashCmdList.UDLBLTEST=function(input)
    if combat() then return end
    setup()
    resize()
    window:Show()
    if H.invalid then return home() end
    if UDLBlackLedgerTestSaveFailed then
        UDLBlackLedgerTestSaveFailed=nil
        page("message","Saving failed.")
        card("The previous report was kept","Check your results before sending.")
        line(405,{{"Continue",home}})
        return
    end
    if H.running then return scan() end
    if H.code and live() then
        if input=="group" then return group() end
        if type(input)=="string" and input:match("^%d+%.%d+$") then
            for idx,entry in ipairs(H.checklist) do
                if entry.key==input and canAsk(idx) then return question(idx) end
            end
        end
        local id=tonumber(input)
        if id and H.ids[id] then
            local idx=H.stepOf[id]
            if idx and canAsk(idx) and H.verdict(id)==3 then return question(idx) end
            return results()
        end
    end
    home()
end
for _,event in ipairs({"ADDON_LOADED","PLAYER_LOGIN","PLAYER_LOGOUT","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","PLAYER_ENTERING_WORLD","ZONE_CHANGED_NEW_AREA","UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED"}) do
    boot:RegisterEvent(event)
end
boot:SetScript("OnEvent",function(self,event,name,isReload)
    if event=="ADDON_LOADED" and name==addon then
        self:UnregisterEvent(event)
        H.invalid=not pcall(H.restore,UDLBlackLedgerTestDB)
        H.reportReady=not H.invalid and UDLBlackLedgerTestDB~=nil
    elseif event=="PLAYER_LOGIN" then
        self:UnregisterEvent(event)
        if not H.code or H.invalid then return end
        if H.notes[12]=="1" then
            H.notes[13]=nil
            H.handoff=true
            H.notes[12]=nil
        end
        if H.notes[9]=="1" and live() then H.record(true) end
        if H.read and H.prior and live() then
            local ok,current=pcall(function()
                local size,scale,simple,sharing=H.read("settings")
                if not size then return "" end
                if type(scale)=="number" and scale>0 and scale<10 then scale=math.floor(scale*100+0.5) end
                return H.nums(size,scale,simple,sharing)
            end)
            if ok and current~="" then H.note(8,H.prior==current and 1 or 0) end
        end
        if H.compareReload then pcall(H.compareReload,true) end
        afterReload()
    elseif event=="PLAYER_REGEN_DISABLED" then
        H.fighting=true
        if window then window:Hide() end
        interrupt(1)
        marker()
    elseif event=="PLAYER_REGEN_ENABLED" then
        H.fighting=nil
        if H.combatBar then H.combatBar:Hide() end
        if H.recording then
            local _,waiting=queue()
            if #waiting>0 then
                print("Black Ledger Test Helper has "..#waiting..(#waiting==1 and " question" or " questions").." waiting. Type /bltest.")
            end
        end
        afterReload()
    elseif event=="PLAYER_LOGOUT" and H.code and not H.invalid then
        interrupt(3)
        if H.captureReload then pcall(H.captureReload) end
        H.save()
    elseif event=="PLAYER_ENTERING_WORLD" or event=="ZONE_CHANGED_NEW_AREA" then
        if event=="PLAYER_ENTERING_WORLD" and H.reloadWorld then pcall(H.reloadWorld,isReload) end
        local stopped=H.running
        interrupt(2)
        if stopped and window and window:IsShown() and not combat() then home("Scan interrupted by travel. Scan again when ready.") end
        local entry=questionID and H.checklist and H.checklist[questionID]
        if window and window:IsShown() and questionID and not (entry and entry.afterInstance and canAsk(questionID)) then close() end
        afterReload()
    elseif (event=="UI_SCALE_CHANGED" or event=="DISPLAY_SIZE_CHANGED") and window then
        resize()
    end
end)
