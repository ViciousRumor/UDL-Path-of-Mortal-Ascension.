local _,H=...
H.waitFor[1490]="overflow then clear Member Notes, 5s each"
H.waitFor[1502]="drag the unlocked shield, then click to open"

local function bars(x)
    if not (x.noteBars and x.noteOther) then return 3 end
    return x.noteBars==x.noteOverflow and x.noteOther==0 and 1 or 2
end
-- Keep the click tied to this recording and a continuous series of samples.
local pending
function H.controlProof(a,b,ev,ctx)
    if b.noteEdit and (b.noteEdit~=a.noteEdit or b.noteVisit~=a.noteVisit) then
        if b.noteOverflow==1 then
            H.prove(1490,bars(b),3)
        elseif b.noteOverflow==0 then
            local paired=a.noteVisit==b.noteVisit and a.noteEdit and b.noteEdit>a.noteEdit and a.noteOverflow==1
            if paired or bars(b)==2 then H.prove(1490,paired and bars(a) or 3,bars(b)) end
        end
    end
    local same=pending==a
    pending=nil
    if not (a.shieldEnd and b.shieldEnd and b.shieldMove and b.shieldOpen) then return end
    local fresh=b.shieldEnd==a.shieldEnd+1
    if not fresh and not (same and b.shieldEnd==a.shieldEnd and b.shieldMove==a.shieldMove) then return end
    if b.shieldOpen==0 then pending=b end
    if fresh or b.shieldOpen~=a.shieldOpen then
        H.prove(1502,b.shieldMove,b.shieldOpen==0 and 3 or b.shieldOpen)
    end
end
