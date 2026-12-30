local _,H=...
-- Only completed actions emit a new numbered observation. Two actions
-- inside one sample interval are ambiguous, so never combine their steps.
local counts={[17]=3,[27]=3,[110]=2,[127]=2,[216]=1,[237]=3,[243]=3,[523]=2,[557]=2,[890]=3}
H.waitFor[523]="bound bounty sample"
H.waitFor[557]="solo Hold key"
H.waitFor[890]="pin key then Keys"
H.waitFor[17]="journal proof"
H.waitFor[27]="three shortcut keys"
H.waitFor[110]="proof then Phylactery"
H.waitFor[127]="two Streamer presses"
H.waitFor[216]="a guildless member"
H.waitFor[237]="both size limits"
H.waitFor[243]="loot drag and reset"

function H.actionProof(a,b,ev,ctx)
    if ev.PLAYER_ENTERING_WORLD or ev.ZONE_CHANGED_NEW_AREA then return end
    for id,n in pairs(counts) do
        local key="action"..id
        if type(a[key])=="number" and a[key]>=0 and b[key]==a[key]+1 then
            local answers={}
            for i=1,n do
                local x=b[key.."_"..i]
                answers[i]=(x==1 or x==2) and x or 3
            end
            H.prove(id,unpack(answers))
        end
    end
end
