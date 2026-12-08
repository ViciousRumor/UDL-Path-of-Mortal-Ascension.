local frame=CreateFrame("Frame")
local db
local function safe(fn,...)
 if type(fn)~="function" then return nil end
 local ok,v=pcall(fn,...)
 if ok and (type(v)=="string" or type(v)=="number") then
  if type(issecretvalue)=="function" and issecretvalue(v) then return nil end
  return v
 end
end
local function record(kind,detail)
 if not db then return end
 local name=safe(UnitName,"player") or "unknown"
 local stamp=safe(time) or 0
 db.entries[#db.entries+1]={kind=kind,detail=detail,character=name,stamp=stamp,assignment=db.assignment or ""}
 if #db.entries>500 then table.remove(db.entries,1) end
end
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent",function(_,event,name)
 if event=="ADDON_LOADED" and name=="BlackLedger" then
  UDLBlackLedgerDB=type(UDLBlackLedgerDB)=="table" and UDLBlackLedgerDB or {}
  db=UDLBlackLedgerDB
  db.entries=type(db.entries)=="table" and db.entries or {}
  print("UDL Black Ledger alpha: /udlbl help")
 end
end)
SLASH_UDLBL1="/udlbl"
SlashCmdList.UDLBL=function(msg)
 if not db then return end
 local cmd,arg=msg:match("^(%S*)%s*(.-)$")
 if cmd=="assign" and arg~="" then db.assignment=arg:sub(1,100);record("assignment",db.assignment)
 elseif cmd=="note" and arg~="" then record("manual",arg:sub(1,500))
 elseif cmd=="snapshot" then
  local level=safe(UnitLevel,"player")
  record("snapshot","Level: "..tostring(level or "unavailable"))
 elseif cmd=="export" then
  local lines={"UDL Black Ledger alpha — LOCAL UNVERIFIED EVIDENCE"}
  for _,e in ipairs(db.entries) do lines[#lines+1]=tostring(e.stamp).." | "..tostring(e.character).." | "..tostring(e.assignment).." | "..tostring(e.kind).." | "..tostring(e.detail) end
  if not UDLBlackLedgerExport then
   local w=CreateFrame("Frame","UDLBlackLedgerExport",UIParent,"BackdropTemplate")
   w:SetSize(520,340);w:SetPoint("CENTER");w:SetFrameStrata("DIALOG")
   w:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background"})
   local scroll=CreateFrame("ScrollFrame",nil,w,"UIPanelScrollFrameTemplate")
   scroll:SetPoint("TOPLEFT",16,-16);scroll:SetPoint("BOTTOMRIGHT",-32,44)
   local edit=CreateFrame("EditBox",nil,scroll);edit:SetMultiLine(true);edit:SetFontObject(ChatFontNormal);edit:SetWidth(460);edit:SetAutoFocus(false);scroll:SetScrollChild(edit);w.edit=edit
   local close=CreateFrame("Button",nil,w,"UIPanelButtonTemplate");close:SetSize(100,24);close:SetPoint("BOTTOM",0,10);close:SetText("Close");close:SetScript("OnClick",function() w:Hide() end)
  end
  UDLBlackLedgerExport.edit:SetText(table.concat(lines,"\n"));UDLBlackLedgerExport:Show();UDLBlackLedgerExport.edit:SetFocus();UDLBlackLedgerExport.edit:HighlightText()
 else print("/udlbl assign ID | note TEXT | snapshot | export") end
end
