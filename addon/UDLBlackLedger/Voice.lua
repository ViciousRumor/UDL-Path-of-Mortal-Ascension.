local _, ns = ...

-- 0.100.0: Myrkul speaks and Streamer mode.
-- Myrkul speaks: one recorded voice for the guild. Each alert that has a line plays it in place of its sound.
-- The files are in Media\Voice, one for each alert key. An addon cannot list files, so the keys are listed here.
-- A line the game cannot play falls back to the alert's old sound. The text alert never changes.
-- Streamer mode: one switch and one key. Member names read as Member 1, Member 2 and so on in the window, the
-- trackers and the alerts, and the screens that hold notes, evidence and Council work are covered.

ns.VOICE_DIR = "Interface\\AddOns\\UDLBlackLedger\\Media\\Voice\\"
ns.VOICE_KEYS = {"calltoarms", "enemyseen", "kill", "death", "warhorn", "warkill", "blacklistseen", "blacklistkill",
    "slipping", "groundheld", "markearned", "shield", "avenged", "reviewanswer", "reviewask", "tips", "warband",
    "duelask", "tourney", "drill", "blooding", "huntedrise", "huntedfall", "skull", "huntednear", "crownheld",
    "crownstolen", "crownlost", "crownthief", "phylgrade", "phylshatter", "wraithwalk_begin",
    "wraithwalk_end", "wraithword", "wraithassist", "wraithdebt", "pactoffer", "pactstreak", "vow", "vowkept",
    "wardenask", "wardenarrive", "wardensave", "lureopen", "lurebite", "lurecatch", "lurereport", "trapsprung",
    "callanswered", "escort"}
ns.VOICE = {}
for _, k in ipairs(ns.VOICE_KEYS) do ns.VOICE[k] = true end
-- The four alerts older than the alert center. Each has its own on or off under Myrkul speaks.
ns.VOICE_CORE = {{"calltoarms", "Call to Arms"}, {"enemyseen", "Enemy alert"}, {"kill", "A soul claimed"}, {"death", "Your death"}}
-- Volume: Loud plays on the game's Master volume alone. Normal and Soft follow the game's Dialog volume, and
-- Soft plays a quieter copy of each line.
ns.VOICE_VOLUMES = {{key = "loud", name = "Loud", channel = "Master", dir = ""},
    {key = "normal", name = "Normal", channel = "Dialog", dir = ""},
    {key = "soft", name = "Soft", channel = "Dialog", dir = "Soft\\"}}
function ns.voiceVolume(ui)
    local want = ui and ui.voiceVolume or "normal"
    for i, v in ipairs(ns.VOICE_VOLUMES) do if v.key == want then return v, i end end
    return ns.VOICE_VOLUMES[2], 2
end
function ns.voiceVolumeNext(ui)
    local _, i = ns.voiceVolume(ui)
    ui.voiceVolume = ns.VOICE_VOLUMES[i % #ns.VOICE_VOLUMES + 1].key
    return ui.voiceVolume
end
-- The line for an alert. The Wraith Walk has two: one when it begins and one when it ends.
-- Offer and call-to-action recordings are skipped when the alert text is for an ended, cancelled, removed, failed, or duel night event.
function ns.voiceKey(key, text)
    local low = tostring(text or ""):lower()
    if key == "wraithwalk" then return low:find("ends", 1, true) and "wraithwalk_end" or "wraithwalk_begin" end
    if low:find("^sample:") then return key end
    if key == "pactoffer" then
        if low:find("offers you a blood pact", 1, true) then return key end
        if low:find("broke", 1, true) then return nil end
    elseif key == "tourney" then
        if low:find("cancelled", 1, true) or low:find("canceled", 1, true) then return nil end
    elseif key == "warhorn" then
        if low:find("%f[%a]ends%f[%A]") or low:find("%f[%a]ended%f[%A]") or low:find("%f[%a]expired%f[%A]") then return nil end
    elseif key == "wardenask" then
        if low:find("asks to join", 1, true) then return key end
        if low:find("took you off", 1, true) or low:find("removed", 1, true) or low:find("approved", 1, true) then return nil end
    elseif key == "escort" then
        if low:find("needs an escort", 1, true) then return key end
        if low:find("arrived", 1, true) or low:find("nothing counts", 1, true) or low:find("failed", 1, true) then return nil end
    elseif key == "drill" then
        if low:find("duel night", 1, true) then return nil end
    end
    return key
end
-- Is the line of a core alert on? Every line is on until the member turns it off.
function ns.voiceCoreOn(ui, key)
    return not (ui and type(ui.voiceCore) == "table" and ui.voiceCore[key] == false)
end
function ns.voiceCoreFlip(ui, key)
    ui.voiceCore = type(ui.voiceCore) == "table" and ui.voiceCore or {}
    ui.voiceCore[key] = not ns.voiceCoreOn(ui, key)
    return ui.voiceCore[key]
end
-- The files to try for a line, in order: the chosen volume, then the plain file.
function ns.voiceFiles(ui, line)
    if not ns.VOICE[line] then return {} end
    local v = ns.voiceVolume(ui)
    local out = {{file = ns.VOICE_DIR .. v.dir .. line .. ".ogg", channel = v.channel}}
    if v.dir ~= "" then out[2] = {file = ns.VOICE_DIR .. line .. ".ogg", channel = v.channel} end
    return out
end

-- Streamer mode --------------------------------------------------------------------------------------------------
ns.stream = ns.stream or {on = false, alias = {}, exact = {}, fold = {}, multi = {}, multiFirst = {}, count = 0, rev = 0}
-- Screens covered while streaming: Council work, notes about members and evidence.
ns.STREAM_HIDDEN = {seals = true, watch = true, membernotes = true, rosterbook = true, postnotice = true, council = true,
    deeds = true, ranks = true, trials = true, operations = true, cdeeds = true, mentornotes = true, memberrecord = true,
    evaluation = true, evidence = true, judgments = true, witness = true, examine = true, orderexams = true, myrecord = true,
    mentor = true, ordermentor = true, reviews = true,
    chronicle = true, chronicles = true, recruitment = true,
    readiness = true, epic = true, campaign = true, activities = true, myactivities = true, service = true, decree = true}
local function utf8Upper(s)
    return (tostring(s or ""):upper():gsub("\195([\160-\182\184-\190])", function(b)
        return "\195" .. string.char(b:byte(1) - 32)
    end))
end
-- Words the addon uses itself are never masked, so a member called Bone does not turn Bone Deck into Member 4 Deck.
function ns.streamSafeWords()
    if ns.stream.safe then return ns.stream.safe end
    local safe = {}
    local function take(text) for w in tostring(text):gmatch("%a+") do safe[w] = true end end
    for _, w in ipairs(ns.WORDS or {}) do take(w[1]) end
    for _, f in ipairs(ns.FEATURES or {}) do take(f.name) end
    for _, w in ipairs({"Member", "Black", "Ledger", "Inner", "Council", "Knight", "Squire", "Initiate", "Recruit", "Officer",
        "Mentor", "Souls", "Favor", "Path", "Home", "Guild", "Order", "Settings", "Sample", "Myrkul", "Undead", "Lords"}) do safe[w] = true end
    ns.stream.safe = safe
    return safe
end
-- Give every member a number. names: a table keyed by name, or a list of names. The numbers follow the alphabet,
-- so they stay the same while the roster does.
function ns.streamNames(names, me)
    local list, seen = {}, {}
    local function add(n)
        if type(n) ~= "string" then return end
        n = ns.shortName and ns.shortName(n) or n
        if n ~= "" and not seen[n] then seen[n] = true; list[#list+1] = n end
    end
    for k, v in pairs(names or {}) do
        if type(k) == "string" then
            add(k)
            if type(v) == "table" and type(v.display) == "string" then add(v.display) end
        elseif type(v) == "string" then
            add(v)
        elseif type(v) == "table" and type(v.display) == "string" then
            add(v.display)
        end
    end
    if me then add(me) end
    table.sort(list)
    local safe = ns.streamSafeWords()
    local alias, exact, fold, multi, multiFirst = {}, {}, {}, {}, {}
    for i, n in ipairs(list) do
        local label = "Member " .. i
        local up = utf8Upper(n)
        exact[n] = label
        if up ~= n then exact[up] = label end
        if n:find(" ", 1, true) then
            if not safe[n] then alias[n] = label end
            multi[n] = label
            if up ~= n then multi[up] = label end
            local first = n:match("^([^%s]+)")
            if first then
                local fup = utf8Upper(first)
                multiFirst[first] = true
                multiFirst[fup] = true
                if not safe[first] and not fold[first] then
                    fold[first] = label
                    if fup ~= first and not safe[fup] and not fold[fup] then fold[fup] = label end
                end
            end
        elseif not safe[n] then
            alias[n] = label
            fold[n] = label
            if up ~= n and not safe[up] then fold[up] = label end
        end
    end
    ns.stream.alias, ns.stream.exact, ns.stream.fold = alias, exact, fold
    ns.stream.multi, ns.stream.multiFirst = multi, multiFirst
    ns.stream.count, ns.stream.rev = #list, (ns.stream.rev or 0) + 1
    return alias
end
function ns.streamName(name)
    if not ns.stream.on or type(name) ~= "string" or name == "" then return name end
    local s = ns.shortName and ns.shortName(name) or name
    local exact = ns.stream.exact
    local ex = exact and (exact[s] or exact[name] or exact[utf8Upper(s)])
    if ex then return ex end
    return ns.streamMask(name)
end
-- Mask every member name in a text. Color codes sit right against names, so they are set apart first.
function ns.streamMask(text)
    if type(text) ~= "string" or text == "" then return text end
    local exact, fold, multi, multiFirst = ns.stream.exact, ns.stream.fold or ns.stream.alias, ns.stream.multi, ns.stream.multiFirst
    if not (exact and next(exact)) and not (fold and next(fold)) then return text end
    if exact then
        if exact[text] then return exact[text] end
        local lead, body, tail = text:match("^(%s*|c%x%x%x%x%x%x%x%x%s*)(.-)(%s*|r%s*)$")
        if lead and exact[body] then return lead .. exact[body] .. tail end
        local l2, b2, t2 = text:match("^(%s*)(.-)(%s*)$")
        if exact[b2] then return l2 .. exact[b2] .. t2 end
    end
    local s = text:gsub("(|c%x%x%x%x%x%x%x%x)", "%1\001"):gsub("(|r)", "%1\001")
    if multi and next(multi) then
        local out, pos, len = {}, 1, #s
        while pos <= len do
            local a, b = s:find("[%a\128-\255]+", pos)
            if not a then out[#out+1] = s:sub(pos); break end
            local w1 = s:sub(a, b)
            if multiFirst[w1] and s:sub(b + 1, b + 1) == " " then
                local a2, b2 = s:find("^[%a\128-\255]+", b + 2)
                local pair = a2 and multi[w1 .. " " .. s:sub(b + 2, b2)]
                if pair then
                    out[#out+1] = s:sub(pos, a - 1)
                    out[#out+1] = pair
                    pos = b2 + 1
                else
                    out[#out+1] = s:sub(pos, b)
                    pos = b + 1
                end
            else
                out[#out+1] = s:sub(pos, b)
                pos = b + 1
            end
        end
        s = table.concat(out)
    end
    if fold and next(fold) then
        s = s:gsub("[%a\128-\255][%a\128-\255]*", fold)
    end
    return (s:gsub("\001", ""))
end
function ns.streamText(text)
    if not ns.stream.on then return text end
    return ns.streamMask(text)
end
