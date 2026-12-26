-- Names every button that shows no sign it was pressed: no message, no change on screen, no chat line, no sound.
-- Run from the repository root: PART=0/3 lua5.1 tests/addon/silent.lua Rumor
local WHO = arg[1] or "Rumor"
AFTER = function(c, G, ns, pe, env)
    io.stdout:setvbuf("line")
    if env.C_Map and not env.C_Map.HasUserWaypoint then env.C_Map.HasUserWaypoint = function() return false end end
    local frame = env.UDLBlackLedgerFrame
    local PART, OF = tostring(os.getenv("PART") or "0/1"):match("(%d+)/(%d+)")
    PART, OF = tonumber(PART), tonumber(OF)
    local said, count, seen, pressed = 0, 0, {}, 0
    env.print = function() said = said + 1 end
    for _, k in ipairs({"PlaySound", "PlaySoundFile", "SendChatMessage", "ReloadUI", "StaticPopup_Show"}) do env[k] = function() said = said + 1 return true end end
    if type(env.DEFAULT_CHAT_FRAME) == "table" then env.DEFAULT_CHAT_FRAME.AddMessage = function() said = said + 1 end end
    local function up(f) return rawget(f, "parentFrame") end
    local memo
    local function on(f)
        if type(f) ~= "table" or f == env.UIParent then return true end
        if memo[f] == nil then memo[f] = f.shown and on(up(f)) or false end
        return memo[f]
    end
    local function under(f, view) local n = 0; while type(f) == "table" and n < 40 do if f == view then return true end f = up(f); n = n + 1 end return false end
    local function snap()
        memo = {}
        local out = {}
        for _, f in ipairs(env.frames) do if on(f) then
            out[#out+1] = tostring(f); out[#out+1] = tostring(f.text); out[#out+1] = tostring(f.udlMain); out[#out+1] = tostring(f.focused)
            for _, x in ipairs(rawget(f, "regs") or {}) do if x.shown then out[#out+1] = tostring(x.text); local col = rawget(x, "color"); if col then out[#out+1] = tostring(col[1]) end local a = rawget(x, "kSetTextColor"); if a then out[#out+1] = tostring(a[1]) end end end
        end end
        return table.concat(out, "\1")
    end
    local function deep(v, n)
        if type(v) ~= "table" or (n or 0) > 5 then return tostring(v) end
        local out = {}; for k, x in pairs(v) do out[#out+1] = tostring(k) .. "=" .. deep(x, (n or 0) + 1) end
        table.sort(out); return "{" .. table.concat(out, ",") .. "}"
    end
    local keys = {}
    for _, key in ipairs(pe.order) do if pe.views[key] and (not pe.cards[key] or pe.cards[key]:IsShown()) then keys[#keys+1] = key end end
    keys[#keys+1] = "settings"
    for i, key in ipairs(keys) do if i % OF == PART then
        frame:Show(); pcall(G.openView, key); pcall(pe.refresh); pcall(G.layout)
        local view, list = pe.views[key], {}
        memo = {}
        for _, f in ipairs(env.frames) do if f.kind == "Button" and f.scripts and f.scripts.OnClick and under(f, view) and on(f) and not (rawget(f, "kEnableMouse") and rawget(f, "kEnableMouse")[1] == false) then list[#list+1] = f end end
        for _, f in ipairs(list) do
            memo = {}
            local label = type(f.text) == "string" and f.text:gsub("\n.*", "") or ""
            if label == "" then
                for _, x in ipairs(rawget(f, "regs") or {}) do if label == "" and x.shown and type(x.text) == "string" and x.text ~= "" then label = "row " .. x.text:gsub("|c%x%x%x%x%x%x%x%x", ""):sub(1, 40) end end
                local at = debug.getinfo(f.scripts.OnClick, "S")
                if label == "" then label = "no words" end
                label = label .. "  <" .. at.short_src:gsub(".*/", "") .. ":" .. at.linedefined .. ">"
            end
            local id = key .. ": " .. label
            if on(f) and not (rawget(f, "kEnableMouse") and rawget(f, "kEnableMouse")[1] == false) and label ~= "" and not seen[id] and not f.off then
                seen[id] = true; pressed = pressed + 1
                pe.status:SetText("")
                local before = snap(); said = 0
                local was = deep(pe.db.ui)
                local ok, why = pcall(f.scripts.OnClick, f, "LeftButton")
                if not ok then count = count + 1; io.write(id, " ERROR ", tostring(why), "\n")
                elseif said == 0 and snap() == before and deep(pe.db.ui) == was then count = count + 1; io.write(id, "\n") end
                if G.nav and G.nav.view ~= key then pcall(G.openView, key) end
            end
        end
    end end
    io.write(("%s: %d silent of %d buttons, %d s\n"):format(WHO, count, pressed, os.clock()))
    os.exit(0)
end
assert(loadfile("tests/addon/draw.lua"))(WHO, nil, "", "tests/addon/widths.lua", assert(io.open("tests/addon/fitlong.lua")):read("*a"))
