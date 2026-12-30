local _,H=...
-- Only a click can select a literal command. No pasted arguments, shares, purchases,
-- reward actions, settings changes, resets, reloads or arbitrary slash dispatch.
local fixed={
    [1]={""}, [30]={"test wars"}, [31]={"test blacklist"},
    [95]={"groupquests before deadmines"}, [99]={"ready","keys repair"},
    [111]={"link run Deadmines"}, [120]={"test ghost","replay stop"},
    [121]={"test ghost"}, [122]={"test voice"}, [123]={"test voice"},
    [125]={"test wraith"}, [136]={"splash"}, [137]={""}, [141]={"layout"},
    [165]={"test marks"}, [168]={"test fit"}, [169]={"test fit"}, [176]={"alert war horn"},
    [179]={"speed","test speed"}, [190]={"test kos"}, [199]={"gametest elite"},
    [208]={"gametest rank"}, [211]={"test spared"}, [215]={"gametest"},
    [216]={"gametest guild"}, [224]={"test card","test hunted"}, [238]={"test fit"},
    [243]={"test loot"}, [496]={"speed"}, [498]={"speed"}, [506]={"test zonedanger"},
    [508]={"test camping"}, [523]={"test quickbounty"},
    [527]={"test cityraid","test portraitframes"}, [562]={"want"}, [563]={"want"},
    [567]={"shop who"}, [578]={"spelunker"}, [1420]={"layout"}, [354]={"gametest"}, [355]={"gametest"},
    [720]={"trespass"}, [419]={"gametest"}, [1451]={"ghost Deadmines"},
    [478]={"gametest"}, [483]={"gametest"}
}
-- /blackledger check is handled by Read it now, without printing local chat.
H.shows={}
for id in pairs(fixed) do H.shows[id]=true end
local steps={}
local function run(id)
    local list=fixed[id]
    if not list or not H.code or not H.read or not H.read("profile") or H.running
        or InCombatLockdown and InCombatLockdown() then return "Leave combat, practice and other checks first." end
    local index=steps[id] or 1
    if H.questions and H.questions[id] and #list>1 then
        -- A retry starts at the first command. Reload can resume the
        -- second command only when this attempt has its first proof.
        local latest=H.steps[id] or {}
        if not latest[1] or latest[1].answer~=1 then index=1
        elseif not latest[2] or latest[2].answer~=1 then index=2 end
    end
    local command=list[index]
    local fn=SlashCmdList and SlashCmdList.UDLBLACKLEDGER
    if type(fn)~="function" then return "The Ledger command is unavailable." end
    local previous,_,_,_,_,_,_,_,_,_,layout=H.read("show",id,index)
    if command=="layout" and layout==1 then return "Layout is already open. Select Done before trying again." end
    local ok,result=pcall(fn,command)
    local serial,worked,seen,words,inside,sound,alerts,answered,number,issues=H.read("show",id,index)
    if serial==nil then return "The Ledger has no measurement. Leave this check open." end
    local sample=command:match("^test ")
    local fresh=serial~=previous
    local accepted=ok and result~="locked" and (not sample or fresh and worked==1)
    if not sample or not fresh then
        sound,alerts,answered,number,issues=0,0,0,0,0
        if ok and type(result)=="string" and result~="locked" and result~="" then
            answered=1
            if command=="gametest elite" then
                number=tonumber(result:match("(%d+) found in ")) or 0
                issues=result:find("Elite and group quests: blocked",1,true) and 1 or 0
            elseif command=="keys repair" then number=tonumber(result:match("Lowest piece (%d+)%%")) or 0 end
        end
    end
    local status=accepted and 1 or 0
    H.note(30000+id,index,status,seen,words,inside,sound,alerts,answered,number,issues)
    if not accepted then return "The Ledger could not run the sample. Check your settings." end
    if H.sampleEvidence then H.sampleEvidence(id,index,fresh,seen,sound) end
    if id==238 and fresh and number>0 and issues>=0 then
        H.mark(id,1,issues==0 and 1 or 2,number,issues,0,number)
    elseif id==199 and answered==1 and (number>0 or issues>0) then
        H.mark(id,1,number>0 and 1 or 2,1,number,issues,0)
    end
    steps[id]=index%#list+1
    local msg="/bl "..command
    if seen==1 then
        msg=msg..(words==1 and "  Text shown." or "  Shown.")..(inside==1 and " In bounds." or inside==2 and " Outside." or "")
    elseif answered==1 then msg=msg.."  Answered." end
    if sound~=0 then msg=msg..(sound==1 and " Sound accepted." or " Sound refused.") end
    if #list>1 then msg=msg.." Next: /bl "..list[steps[id]] end
    return msg
end
function H.showIt(id,callback)
    local ok,text=pcall(run,id)
    callback(ok and text or "No measurement. Leave this check open.")
end
