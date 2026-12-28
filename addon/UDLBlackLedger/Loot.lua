local _, ns = ...

-- Loot agreement (0.167.0, New ideas 60). Before a dungeon the leader picks one plain loot rule, and everyone taps Agree.
-- It travels inside the group beside the pace (Group.lua) and lives in memory only. The addon rolls nothing, changes no
-- loot setting of the game and hands out nothing: it shows the rule the group agreed on beside each roll.
--   L:number:rule     the leader's pick     A:number:rule     one member agrees. The number changes with each group.
ns.LOOT_RULES = {
    {key = "wear", name = "Need to wear", line = "Need only what you will wear now"},
    {key = "one", name = "One Need each", line = "One Need each, then Greed"},
    {key = "greed", name = "All Greed", line = "Everyone rolls Greed"},
    {key = "ask", name = "Ask first", line = "Ask in party chat before you Need"},
}
function ns.lootPick(b, token, rule)
    if not ns.LOOT_RULES[rule] then return false end
    if b.loot and b.loot.rule == rule and b.loot.token == token then return "same" end
    -- A new rule needs every member to agree again. Whoever picked it agrees to it.
    b.loot = {rule = rule, token = token, agree = {[token] = true}}
    return "new"
end
function ns.lootAgree(b, token, rule, size)
    if not (b.loot and b.loot.rule == rule) then return false end
    return ns.groupAnswer(b.loot.agree, token, true, size)
end
function ns.lootCount(b)
    local n = 0
    for _ in pairs(b.loot and b.loot.agree or {}) do n = n + 1 end
    return n
end
function ns.lootLine(b, size)
    if not b.loot then return "Loot rule: not picked" end
    local n = ns.lootCount(b)
    return ("Loot: %s. %s"):format(ns.LOOT_RULES[b.loot.rule].line, n >= size and "All agree" or ("%d of %d agree"):format(n, size))
end
function ns.lootFind(text)
    text = tostring(text or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return nil end
    for i, r in ipairs(ns.LOOT_RULES) do if r.key == text or tostring(i) == text or r.name:lower():sub(1, #text) == text then return i end end
    return nil
end
function ns.lootText(kind, token, rule) return ("%s:%d:%d"):format(kind == "rule" and "L" or "A", token, rule) end
function ns.lootRead(text)
    local kind, token, rule = tostring(text):match("^([LA]):(%d+):(%d)$")
    rule = tonumber(rule)
    if not kind or not ns.LOOT_RULES[rule] then return nil end
    return {kind = kind == "L" and "lootrule" or "lootagree", token = tonumber(token), value = rule}
end
-- How long the rule stays beside a roll, in seconds. The game may say seconds or thousandths.
function ns.lootSeconds(rollTime)
    local t = tonumber(rollTime) or 60
    if t > 1000 then t = t / 1000 end
    return math.max(10, math.min(300, t))
end
-- What practice walks through, one step for each /bl practice loot.
ns.PRACTICE_LOOT = {"rule", "agree", "roll"}
