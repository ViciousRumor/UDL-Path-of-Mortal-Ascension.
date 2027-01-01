-- Draws the approved floater mockup (N-132): python3 tools/draw-addon.py officer home out.png --all --scale 2 --lua with this file's text.
-- A sketch to measure from, not code to copy: it makes new textures each time it runs.
local print0=print; local print=function(...) local t={...}; for i=1,select("#",...) do t[i]=tostring(t[i]) end; print0(table.concat(t," ")) end
local function T(n,...) local ok,e=pcall(...); if not ok then print("FAIL",n,e) end end
for _,k in ipairs({"waiting","run","daily","goal","pvp"}) do T(k,G.setTracker,k,true) end
T("camp",G.runTest,"camping")
T("company",G.companyShow,{place="Stratholme",list={krag={name="Krag",class="WARRIOR",level=32,none=true}}})
T("loot",function() local f=G.ltBarMake(); if f.text then f.text:SetText("Loot rule: Need before Greed") end f:Show() end)
T("splash",G.spShow,nil,true)
T("menu",function() if not (G.menuPiece and G.menuPiece:IsShown()) then G.menuShow(env.UIParent) end end)
T("layout",function() G.layoutBarBuild():Show() end)
local W=env.UDLBlackLedgerFrame
W:ClearAllPoints(); W:SetPoint("TOPLEFT",env.UIParent,"TOPLEFT",30,-60)
FLOATS={}
local function at(f,x,y,big) if not f then return print("missing",x,y) end f:ClearAllPoints(); f:SetPoint("TOPLEFT",env.UIParent,"TOPLEFT",x,-y); f:Show(); FLOATS[#FLOATS+1]=f; f.bigM=big end
local tr=G.trackerFrames
at(tr.waiting,800,60); at(tr.daily,800,122); at(tr.pvp,800,232); at(tr.goal,800,326)
at(tr.run,800,420)
at(env.UDLBlackLedgerSplash,1060,60,true)
at(env.UDLBlackLedgerCamping,1060,300)
at(env.UDLBlackLedgerCompany,1060,416)
at(env.UDLBlackLedgerLootRule,800,484)
at(env.UDLBlackLedgerLayoutBar,1060,532)
for _,f in ipairs(env.frames) do local n=rawget(f,"name") if type(n)=="string" and n:find("UDLBlackLedgerPiece_") then print(n,f:IsShown()); if f:IsShown() and not n:find("menu") then f:Hide() end end end
if G.menuPiece and G.menuPiece:IsShown() then at(G.menuPiece,1480,300) end
for _,n in ipairs({"UDLBlackLedgerGroupAsk","UDLBlackLedgerMiniBar"}) do if env[n] then env[n]:Hide() end end
if G.tourStrip then T("t",function() G.tourStrip:Hide() end) end
for _,f in ipairs(FLOATS) do print(f.name,f:GetWidth(),f:GetHeight(),f.title and true) end
-- mockup only: the main window's back, edge and title line on every floater
local C=ns.MODERN_COLORS
local function dress(f)
  local w,h=f:GetWidth(),f:GetHeight(); local c=h<40 and 8 or 12; local span=w+h
  for _,k in ipairs({"lookFill","lookBar","lookEdge"}) do if type(f[k])=="table" and f[k].SetShown then f[k]:SetShown(false) end end
  if f.bg then f.bg:Hide() end
  for _,p in pairs({a=f.mPanel,b=f.panel}) do if p.back then for _,b in ipairs({p.back,p.edge}) do for _,x in ipairs(b.parts) do x:Hide(); x:SetAlpha(0) end end end end
  if f.mTop then f.mTop:Hide() end; if f.rule then f.rule:Hide() end; if f.edge and f.edge.Hide then f.edge:Hide() end
  local base=ns.skinBox(f,f,"BACKGROUND",-7,"Fill"); base:Fit(c); base:SetColor(C.ground[1],C.ground[2],C.ground[3],.97); base:SetShown(true)
  local function t(layer,sub,art) return G.modernTex(f,layer,sub,art) end
  local tl,tr,ts,tb=t("BACKGROUND",-6,"CornerTL"),t("BACKGROUND",-6,"CornerTR"),t("BACKGROUND",-6,"Top"),t("BACKGROUND",-6,"Top")
  tl:SetPoint("TOPLEFT",f,"TOPLEFT",0,0); tl:SetSize(c,c); tr:SetPoint("TOPRIGHT",f,"TOPRIGHT",0,0); tr:SetSize(c,c)
  ts:SetPoint("TOPLEFT",f,"TOPLEFT",c,0); ts:SetPoint("TOPRIGHT",f,"TOPRIGHT",-c,0); ts:SetHeight(c); ts:SetTexCoord(c/w,1-c/w,0,c/h)
  tb:SetPoint("TOPLEFT",f,"TOPLEFT",0,-c); tb:SetPoint("TOPRIGHT",f,"TOPRIGHT",0,-c); tb:SetHeight(h-2*c); tb:SetTexCoord(0,1,c/h,(h-c)/h)
  local bw,bh=math.floor(w*.5),math.floor(math.min(h*.6,110))
  if bh>c then
    local br,bb,bs=t("BACKGROUND",-5,"CornerBR"),t("BACKGROUND",-5,"Bottom"),t("BACKGROUND",-5,"Bottom")
    br:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",0,0); br:SetSize(c,c)
    bb:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",0,c); bb:SetSize(bw,bh-c); bb:SetTexCoord(0,1,0,1-c/bh)
    bs:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-c,0); bs:SetSize(bw-c,c); bs:SetTexCoord(0,1-c/bw,1-c/bh,1)
  end
  local along={tl=9,tr=w,bl=h,br=span-9}
  for k,s in pairs(ns.MODERN_CORNERS) do local e=t("OVERLAY",1,"EdgeRing"); e:SetPoint(s.point,f,s.point,0,0); e:SetSize(c,c); e:SetTexCoord(s.col/2,(s.col+1)/2,s.row/2,(s.row+1)/2); e:SetVertexColor(ns.modernRamp(along[k]/span)) end
  local a=t("OVERLAY",1,"RampH"); a:SetPoint("TOPLEFT",f,"TOPLEFT",c,0); a:SetPoint("TOPRIGHT",f,"TOPRIGHT",-c,0); a:SetHeight(1); a:SetTexCoord(c/span,(w-c)/span,0,1)
  a=t("OVERLAY",1,"RampH"); a:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT",c,0); a:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-c,0); a:SetHeight(1); a:SetTexCoord((h+c)/span,(span-c)/span,0,1)
  a=t("OVERLAY",1,"RampV"); a:SetPoint("TOPLEFT",f,"TOPLEFT",0,-c); a:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT",0,c); a:SetWidth(1); a:SetTexCoord(0,1,c/span,(h-c)/span)
  a=t("OVERLAY",1,"RampV"); a:SetPoint("TOPRIGHT",f,"TOPRIGHT",0,-c); a:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",0,c); a:SetWidth(1); a:SetTexCoord(0,1,(w+c)/span,(span-c)/span)
  if f.title and f.udlKey then
    local r=t("ARTWORK",0,"Rule"); G.modernTint(r,C.gold,.6); r:SetPoint("TOPLEFT",f,"TOPLEFT",8,-20); r:SetPoint("TOPRIGHT",f,"TOPRIGHT",-8,-20); r:SetHeight(1)
  end
end
for _,f in ipairs(FLOATS) do local ok,e=pcall(dress,f); if not ok then print("dress",f.name,e) end end
