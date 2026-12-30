local addonName, ns = ...
setfenv(1, ns.panelEnv)

-- Read only the controls already painted by the client. Never open a quiz,
-- change a run filter or prepare a Path. Only numeric outcomes leave here.
function G.helperLabels(key, size, out)
    if size ~= 22 then return end
    local function visible(x)
        return x and x:IsVisible()
    end
    local function text(x)
        local s = x:GetText()
        if issecretvalue and issecretvalue(s) then error("blocked") end
        return s or ""
    end
    local function box(x)
        local l,r,b,t = x:GetLeft(),x:GetRight(),x:GetBottom(),x:GetTop()
        assert(r>l and t>b)
        return {l,r,b,t}
    end
    local function overlaps(a,b)
        return math.min(a[2],b[2])>math.max(a[1],b[1])+1 and math.min(a[4],b[4])>math.max(a[3],b[3])+1
    end
    local function fits(label, host, ...)
        if not visible(label) or text(label)=="" then return 0 end
        local x,room = box(label),box(host)
        if x[1]<room[1]-1 or x[2]>room[2]+1 or x[3]<room[3]-1 or x[4]>room[4]+1 then return 2 end
        for i=1,select("#",...) do
            local neighbor=select(i,...)
            if visible(neighbor) and overlaps(x,box(neighbor)) then return 2 end
        end
        local fs = label.GetFontString and label:GetFontString() or label
        local cut
        if fs.IsTruncated then cut=fs:IsTruncated() end
        if cut~=nil then return cut and 2 or 1 end
        local w,h = fs:GetStringWidth(),fs:GetStringHeight()
        if not w or not h or w<=0 or h<=0 then return 0 end
        if h>x[4]-x[3]+1 then return 2 end
        if w>x[2]-x[1]+1 then
            if fs==label and (not fs.CanWordWrap or fs:CanWordWrap()~=false) then return 0 end
            return 2
        end
        return 1
    end
    local function combine(a,b)
        if a==2 or b==2 then return 2 end
        if a==0 or b==0 then return 0 end
        return 1
    end
    local function quiz()
        local f,q=G.box,G.bbQuiz
        if not visible(f) or not f.spec or f.spec.key~="bossquiz" or not q or q.picked then return end
        local current=q.list[q.at]
        if not current then return end
        -- A long choice is split over several rows. Check every option, so
        -- the widest one is covered even with proportional fonts.
        local words,picks,at=1,1,1
        for _,option in ipairs(current.options) do
            local expected=safeText(option):gsub("%s+"," ")
            local assembled=""
            repeat
                local row=f.rows[at]
                if not row or not visible(row.fs) then return end
                local b=row.btn[1]
                if assembled=="" then
                    if not visible(b) or text(b)~="Pick" then return end
                    picks=combine(picks,fits(b,f,row.fs))
                elseif visible(b) then return end
                words=combine(words,fits(row.fs,f,b))
                assembled=assembled=="" and text(row.fs) or assembled.." "..text(row.fs)
                at=at+1
            until #assembled>=#expected
            if assembled~=expected then return end
        end
        if at>1 then out[1088]={words,picks} end
    end
    local function plan()
        local v,f=views.plan,G.planPage
        if G.planPageMode=="ready" and visible(f) and visible(f.right) then
            if text(f.back)=="Back" then out[1227]={0,fits(f.back,f,f.right,f.step,f.main)} end
        elseif not visible(f) and visible(v.guide) then
            out[1227]={fits(v.guide,v,planSummary,G.planNext,v.prepare,v.epicNext,v.savePlan),0}
        end
    end
    local function campaign()
        local pane=views.operations.lsPane
        if not visible(pane) then return end
        local result
        for _,r in ipairs(pane.rows) do
            if visible(r) and visible(r.name) and text(r.name)~="" then
                result=combine(result,fits(r.name,r,r.sub,r.chip,r.acts[1],r.acts[2]))
            end
        end
        if result then out[1228]={result,0} end
    end
    local function runs()
        local pane=views.runs.mRuns
        if not pane or not visible(pane.pane) then return end
        local dates,names
        for _,r in ipairs(pane.rows) do
            if visible(r) then
                local name,when=r.cols[1],r.cols[2]
                if pane.part=="mine" and text(name)=="Lower Blackrock Spire" then
                    names=combine(names,fits(name,r,when))
                end
                if text(when):match("%d%d%d%d$") then
                    dates=combine(dates,fits(when,r,name,r.cols[3]))
                end
            end
        end
        if dates then out[1228]={0,dates} end
        if names then out[1427]={names} end
    end
    if key=="plan" then pcall(plan)
    elseif key=="operations" then pcall(campaign)
    elseif key=="runs" then pcall(runs) end
    if key=="home" then pcall(quiz) end
end
