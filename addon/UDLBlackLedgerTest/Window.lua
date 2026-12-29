local addon,H=...
local boot=CreateFrame("Frame")
local window,text,copyBox,buttons,home,show,results,filter,part,report
local categories={"Alone","Guildmate","Dungeon","Battleground","All"}
filter=5
_G.UDLBlackLedgerTestReceiver=function(read)
    H.read=read
    _G.UDLBlackLedgerTestReceiver=nil
end
local function label(parent,font,x,y,w)
    local t=parent:CreateFontString(nil,"OVERLAY",font)
    t:SetPoint("TOPLEFT",x,y)
    t:SetWidth(w)
    t:SetJustifyH("LEFT")
    t:SetTextColor(.94,.86,.71)
    return t
end
local function setup()
    window=CreateFrame("Frame","UDLBlackLedgerTestWindow",UIParent,"BackdropTemplate")
    window:SetSize(506,458)
    window:SetPoint("CENTER")
    window:SetFrameStrata("DIALOG")
    window:SetClampedToScreen(true)
    window:EnableMouse(true)
    window:SetMovable(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart",window.StartMoving)
    window:SetScript("OnDragStop",window.StopMovingOrSizing)
    window:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=2})
    window:SetBackdropColor(.055,.045,.055,.99)
    window:SetBackdropBorderColor(.61,.45,.26)
    local icon=window:CreateTexture(nil,"ARTWORK")
    icon:SetSize(42,42); icon:SetPoint("TOPLEFT",15,-9)
    icon:SetTexture("Interface\\AddOns\\UDLBlackLedger\\Media\\Emblem64")
    label(window,"GameFontNormalLarge",66,-21,380):SetText("The Black Ledger   /   Test Helper")
    local close=CreateFrame("Button",nil,window,"UIPanelCloseButton")
    close:SetPoint("TOPRIGHT",-4,-4)
    text=label(window,"GameFontHighlight",23,-63,460)
    copyBox=CreateFrame("EditBox",nil,window,"InputBoxTemplate")
    copyBox:SetSize(430,26); copyBox:SetPoint("TOPLEFT",36,-192); copyBox:SetAutoFocus(false)
    copyBox:SetScript("OnEscapePressed",copyBox.ClearFocus)
    buttons={}
    for i=1,10 do
        local b=CreateFrame("Button",nil,window,"UIPanelButtonTemplate")
        b:SetSize(224,30)
        b:SetPoint("TOPLEFT",23+((i-1)%2)*235,-263-math.floor((i-1)/2)*36)
        buttons[i]=b
    end
    window:SetScript("OnHide",function() report=nil; copyBox:SetText(""); copyBox:ClearFocus() end)
    UISpecialFrames[#UISpecialFrames+1]="UDLBlackLedgerTestWindow"
end
local function page(message,links)
    copyBox:Hide()
    text:SetText(message)
    for i,b in ipairs(buttons) do
        local item=links[i]
        b:SetShown(item~=nil)
        if item then b:SetText(item[1]); b:SetScript("OnClick",item[2]) end
    end
end
local function group()
    page((H.groupText or "Give each player a different code. Press Start on both copies while in the same guild.")..
        "\n\nOnly numbered practice records go over the helper channel. Try entering an instance, leaving and joining again. Refresh to compare counts.",
        {{"Start",function() H.group(true); group() end},{"Refresh",group},{"Stop",function() H.group(false); H.groupText=nil; home() end},{"Back",home}})
end
local function eligible(row) return filter==5 or row[2]==filter end
local function status(id)
    local r=H.results[id]
    return r and (r[2]>0 and 2 or r[1]>0 and 1) or 3
end
local function cycle() filter=filter%5+1; results() end
local sounds={[30]="Sounds\\horn",[122]="Voice\\warhorn",[345]="Voice\\death"}
local function review(start,all,second)
    local i=start
    while H.rows[i] and (not eligible(H.rows[i]) or not all and status(H.rows[i][1])~=3) do i=i+1 end
    local row=H.rows[i]
    if not row then results(); return end
    local id=row[1]
    local function answer(k,reason)
        if H.started and row[2]>=2 and k~=3 then H.pair(id,k) end
        H.mark(id,4,k,reason,row[2],k==3 and 0 or 1)
        review(i+1,all)
    end
    local function wrong()
        local options={}
        for j,s in ipairs({"Missing","Wrong value","Cut off","Overlapping","Silent","Other"}) do
            options[j]={s,function() answer(2,j) end}
        end
        options[7]={"Back",function() review(i,all) end}
        page("Check "..id.."   /   What went wrong?",options)
    end
    local links={{"Looked right",function() answer(1,0) end},{"Something is wrong",wrong},{"Skip",function() answer(3,0) end},{"My results",results},{"Back",home}}
    if sounds[id] then links[6]={"Play sample",function() PlaySoundFile("Interface\\AddOns\\UDLBlackLedger\\Media\\"..sounds[id]..".ogg","Master") end} end
    local function feedback(msg)
        page("Check "..id.."\n\n"..msg,{{"Return to check",function() review(i,all,second) end},{"My results",results},{"Back",home}})
    end
    if H.lines and H.lines[id] then
        links[#links+1]={"Read it now",function()
            local a=H.readLine(id)
            local s=a and a[1] or 0
            feedback((H.lines[id] or "Reading").."\n"..(({[0]="No reading yet. Try the steps first.","Worked","Problem","Partial evidence. Check the remaining steps."})[s] or "No reading yet."))
        end}
    end
    if H.shows and H.shows[id] then
        links[#links+1]={"Show it",function() H.showIt(id,feedback) end}
    end
    local title=("Check %d   /   %s   /   %s"):format(id,categories[row[2]],({"Worked","Problem","Not seen yet"})[status(id)])
    if #row[3]+#row[4]>385 then
        if not second then
            page(title.."\n\n"..row[3],{{"What to expect",function() review(i,all,true) end},{"Back",home}})
            return
        end
        links[#links+1]={"Read steps",function() review(i,all) end}
    end
    page(title.."\n\n"..(second and "" or row[3].."\n\n")..row[4].."\n\nConfirm only after every step. Skip if unsure.",links)
end
results=function()
    local counts,nexts={0,0,0},{}
    for i,row in ipairs(H.rows) do
        if eligible(row) then
            local k=status(row[1])
            counts[k]=counts[k]+1
            if k==3 and #nexts<3 then nexts[#nexts+1]=row[1].."  "..row[3]:sub(1,54) end
        end
    end
    local msg=("%s    Worked %d    Problem %d    Not seen yet %d\n\n%s"):format(categories[filter],counts[1],counts[2],counts[3],table.concat(nexts,"\n"))
    if H.notes[7] then msg=msg.."\n\nScreen passes, issues, unavailable, media failures    "..H.notes[7] end
    if H.notes[8] then msg=msg.."\nSettings after reload    "..(H.notes[8]=="1" and "Match" or "Changed") end
    page(msg,{{"Filter: "..categories[filter],cycle},{"Next check",function() review(1) end},{"Review all",function() review(1,true) end},{"Back",home}})
end
local function finish()
    H.running=nil; H.group(false)
    local s,why=H.save()
    if not s then page(why or "No file saved.",{{"Back",home}}); return end
    -- Keep one packed copy while the report is on screen.
    report,part=s,1
    if not H.started then H.samples={}; H.packed=true end
    local function showPart()
        local total=math.ceil(#report/3500)
        page("Type /reload or log out. Send the owner only this file under _forever_:\n\nWTF\\Account\\<account>\\SavedVariables\\UDLBlackLedgerTest.lua\n\nOr copy the numbered report with Ctrl+C. Part "..part.." of "..total,
            {{"Previous",function() part=math.max(1,part-1); showPart() end},{"Next",function() part=math.min(total,part+1); showPart() end},{"Back",function() report=nil; SlashCmdList.UDLBLTEST() end}})
        copyBox:Show()
        copyBox:SetText(("BLT %d/%d "):format(part,total)..report:sub(3500*(part-1)+1,3500*part))
        copyBox:SetFocus(); copyBox:HighlightText()
    end
    showPart()
end
local function scan(copy)
    page("The game may stutter for a minute.",{{"Stop",function() H.running=nil; home() end}})
    H.inspect(copy,function(msg)
        if H.running then text:SetText(msg.."\n\nThe game may stutter for a minute.") else page(msg,{{"My results",results},{"Back",home}}) end
    end)
end
home=function()
    if H.invalid then page("The previous report could not be verified. Keep it for the owner. No results will be overwritten.",{}); return end
    if not H.read or not H.read("profile") then page("Load The Black Ledger 0.277.0 and leave practice before testing.",{}); return end
    if not H.code or H.picking then
        local options={}
        for i=1,9 do
            local code="T"..i
            options[i]={code,function()
                H.picking=nil
                if not H.code or H.code==code then H.code=code; H.snapshot(); home(); return end
                page("Change "..H.code.." to "..code.."? All your results will use the new code.",
                    {{"Change code",function()
                        H.group(false)
                        H.code=code
                        H.snapshot()
                        home()
                    end},{"Cancel",home}})
            end}
        end
        if H.code then options[10]={"Cancel",function() H.picking=nil; home() end} end
        page("Choose the tester code the owner gave you. Use a different code on each account.",options)
        return
    end
    page(H.code.."    /    "..(H.started and "Recording" or "Recording off")..
        "\n\nCheck everything and Copy the game may cause stutter for a minute. Run outside combat. Recording observes play until stopped. Leave it running while the window is closed.\n\nUse Finish before logging out. Never send the main addon's file.",
        {{"Check everything",function() scan(false) end},{H.started and "Stop recording" or "Start recording",function() H.record(not H.started); home() end},
        {"With a guildmate",group},{"Look and listen",function() review(1) end},{"Copy the game",function() scan(true) end},{"My results",results},{"Finish",finish},{"Change code",function() H.picking=true; home() end}})
end
SLASH_UDLBLTEST1="/bltest"
SlashCmdList.UDLBLTEST=function(input)
    if not window then setup() end
    window:Show()
    if UDLBlackLedgerTestSaveFailed then
        UDLBlackLedgerTestSaveFailed=nil
        page("Saving failed. The previous report was kept. Check your results before sending.",{{"Continue",home}})
        return
    end
    if H.running then return end
    if H.packed then
        report=nil
        H.invalid=not pcall(H.restore,UDLBlackLedgerTestDB)
        if not H.invalid then H.packed=nil end
    end
    if H.code and not H.invalid and H.read and H.read("profile") then
        for i,row in ipairs(H.rows) do
            if tonumber(input)==row[1] then filter=5; review(i,true); return end
        end
    end
    home()
end
boot:RegisterEvent("ADDON_LOADED")
boot:RegisterEvent("PLAYER_LOGIN")
boot:RegisterEvent("PLAYER_LOGOUT")
boot:SetScript("OnEvent",function(self,event,name)
    if event=="ADDON_LOADED" and name==addon then
        self:UnregisterEvent(event)
        H.invalid=not pcall(H.restore,UDLBlackLedgerTestDB)

    elseif event=="PLAYER_LOGIN" then
        self:UnregisterEvent(event)
        if H.read and H.code and not H.invalid and H.notes[9]=="1" then H.record(true) end
        if H.read and H.prior and H.read("profile") and not H.invalid then
            H.note(8,H.prior==H.nums(H.read("settings")) and 1 or 0)
        end
    elseif event=="PLAYER_LOGOUT" and H.code and H.read and not H.invalid and not H.packed then
        H.save()
    end
end)
