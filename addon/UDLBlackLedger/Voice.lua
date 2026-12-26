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
function ns.voiceKey(key, text)
    if key == "wraithwalk" then return tostring(text):find("ends", 1, true) and "wraithwalk_end" or "wraithwalk_begin" end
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
ns.stream = ns.stream or {on = false, alias = {}, count = 0}
-- Screens covered while streaming: Council work, notes about members and evidence.
ns.STREAM_HIDDEN = {seals = true, watch = true, membernotes = true, rosterbook = true, postnotice = true, council = true,
    deeds = true, ranks = true, trials = true, operations = true, cdeeds = true, mentornotes = true, memberrecord = true,
    evaluation = true, evidence = true, judgments = true, witness = true, examine = true, orderexams = true, myrecord = true,
    mentor = true, ordermentor = true, reviews = true,
    chronicle = true, chronicles = true, recruitment = true}   -- 0.250.0: comments on a member, and what people told a recruiter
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
        n = ns.shortName and ns.shortName(n) or tostring(n)
        if type(n) == "string" and n ~= "" and not seen[n] then seen[n] = true; list[#list+1] = n end
    end
    for k, v in pairs(names or {}) do add(type(k) == "string" and k or v) end
    if me then add(me) end
    table.sort(list)
    local safe, alias = ns.streamSafeWords(), {}
    for i, n in ipairs(list) do if not safe[n] then alias[n] = "Member " .. i end end
    ns.stream.alias, ns.stream.count = alias, #list
    return alias
end
-- Mask every member name in a text. Color codes sit right against names, so they are set apart first.
function ns.streamMask(text)
    if type(text) ~= "string" or text == "" or not next(ns.stream.alias) then return text end
    local s = text:gsub("(|c%x%x%x%x%x%x%x%x)", "%1\001"):gsub("(|r)", "%1\001")
    s = s:gsub("[%a\128-\255][%a\128-\255]*", ns.stream.alias)
    return (s:gsub("\001", ""))
end
function ns.streamText(text)
    if not ns.stream.on then return text end
    return ns.streamMask(text)
end
