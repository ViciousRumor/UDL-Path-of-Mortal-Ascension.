-- Error numbers in old reports must keep their meaning as the two addons grow.
local H, handler, row = {}, function() end
local dir = "addon/UDLBlackLedgerTest/"
assert(loadfile(dir .. "Checks.lua"))("UDLBlackLedgerTest", H)
assert(H.sources[1] == "Ads" and H.sources[168] == "Events", "existing source numbers changed")

function CreateFrame() return {SetScript=function() end, RegisterEvent=function() end} end
function time() return 1 end
function GetTime() return 1 end
function geterrorhandler() return handler end
function seterrorhandler(fn) handler = fn end
function H.read() return 0 end
function H.context() return 1 end
function H.nums(...) return table.concat({...}, ",") end
function H.add(_, sample) row = sample end
assert(loadfile(dir .. "Record.lua"))("UDLBlackLedgerTest", H)
H.record(true)
local missing, checked = {}, 0
for _, addon in ipairs({"UDLBlackLedger", "UDLBlackLedgerTest"}) do
    for line in io.lines("addon/" .. addon .. "/" .. addon .. ".toc") do
        -- Only the Ledger's own files, excluding bundled third-party libraries.
        local name = line:match("^%s*([^#%s].*)%.lua%s*$")
        if name and not name:match("^Libs[\\/]") then
            checked, row = checked + 1, nil
            handler("Interface\\AddOns\\" .. addon .. "\\" .. name .. ".lua:42: nil value")
            local id = row and row:match("^X(%d+),42,1,0$")
            local base = name:match("([^\\/]+)$")
            local want = (addon == "UDLBlackLedgerTest" and (base == "Group" or base == "Guild")) and ("Test/" .. base) or base
            if H.sources[tonumber(id)] ~= want then
                missing[#missing + 1] = name
            end
        end
    end
end
assert(#missing == 0, "unknown Lua error sources: " .. table.concat(missing, ", "))
assert(checked >= 176, "missing TOC entries")
print("Helper error sources checked: " .. checked)
