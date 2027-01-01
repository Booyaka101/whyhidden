-- WhyHidden.lua — shows which values the client is hiding from addons, and why.
--
-- The Midnight and Forever clients hand addons "secret values": health, identity,
-- casting and combat data become hidden during restricted content so addons cannot
-- act on them for the player. This addon cannot reveal any of that and does not try.
-- It reads the client's own predicate API (C_Secrets) and reports what is hidden
-- for whatever you point it at.

-- Every C_Secrets call is wrapped: the API is tagged AllowedWhenUntainted and the
-- Forever beta moves week to week, so a signature change must degrade to "unknown"
-- rather than throw. A nil return here always means "could not ask", never "visible".
local function isPublic(value)
    return not issecretvalue or not issecretvalue(value)
end

local function askWith(fn, transform, ...)
    if type(fn) ~= "function" then return nil end
    local ok, result = pcall(fn, ...)
    if ok and isPublic(result) then return transform(result) end
    return nil
end

local function asBoolean(value)
    if type(value) == "boolean" then return value end
    return nil
end

local function asNonEmptyString(value)
    if type(value) == "string" and value ~= "" then return value end
    return nil
end

local function secrecyName(value)
    if type(value) == "string" then return asNonEmptyString(value) end
    if type(value) == "number" then
        if Enum and type(Enum.SecrecyLevel) == "table" then
            for name, level in pairs(Enum.SecrecyLevel) do
                if type(name) == "string" and type(level) == "number" and level == value then
                    return name
                end
            end
        end
        return tostring(value)
    end
    return nil
end

local function ask(fn, ...)
    return askWith(fn, asBoolean, ...)
end

local function askSecrecy(fn, ...)
    return askWith(fn, secrecyName, ...)
end

local function restrictionStatus()
    if C_Secrets then return ask(C_Secrets.HasSecretRestrictions) end
end

-- What can be hidden about a single unit. The label is what the player sees; keep
-- them plain enough to read in a tooltip at a glance.
local UNIT_CHECKS = {
    { label = "name",       predicate = "ShouldUnitIdentityBeSecret",     fn = function(u) return C_Secrets.ShouldUnitIdentityBeSecret(u) end },
    { label = "max health", predicate = "ShouldUnitHealthMaxBeSecret",    fn = function(u) return C_Secrets.ShouldUnitHealthMaxBeSecret(u) end },
    { label = "power",      predicate = "ShouldUnitPowerBeSecret",        fn = function(u) return C_Secrets.ShouldUnitPowerBeSecret(u) end },
    { label = "power max",  predicate = "ShouldUnitPowerMaxBeSecret",     fn = function(u) return C_Secrets.ShouldUnitPowerMaxBeSecret(u) end },
    { label = "stats",      predicate = "ShouldUnitStatsBeSecret",        fn = function() return C_Secrets.ShouldUnitStatsBeSecret() end },
    { label = "casting",    predicate = "ShouldUnitSpellCastingBeSecret", fn = function(u) return C_Secrets.ShouldUnitSpellCastingBeSecret(u) end },
}

local function isHostileUnit(unit)
    if type(UnitCanAttack) ~= "function" then return false end
    local ok, hostile = pcall(UnitCanAttack, "player", unit)
    return ok and isPublic(hostile) and hostile == true
end

local function threatHidden(mobUnit)
    return ask(C_Secrets.ShouldUnitThreatValuesBeSecret, "player", mobUnit)
end

local function threatStateHidden(mobUnit)
    return ask(C_Secrets.ShouldUnitThreatStateBeSecret, "player", mobUnit)
end

local function comparisonHidden(unit)
    if unit == "player" then return nil end
    return ask(C_Secrets.ShouldUnitComparisonBeSecret, "player", unit)
end

local function canCompareUnits(unit)
    if unit == "player" then return nil end
    return ask(C_Secrets.CanCompareUnitTokens, "player", unit)
end

-- The cast bar question mark is the most visible symptom of the whole system, so the
-- spell currently being cast or channelled gets its own answer when there is one.
-- UnitCastingInfo returns spellId 9th; UnitChannelInfo 8th (no castID in between).
local function currentSpell(unit, fn, spellIndex)
    local function read(...)
        local name = ...
        if not isPublic(name) then return nil end
        if name == nil then return false end
        local spellID = select(spellIndex, ...)
        if isPublic(spellID) and type(spellID) == "number" then return spellID end
    end
    -- Keep the full return tuple and inspect only public metadata. A secret name
    -- or spell ID means unknown, not permission to infer the hidden cast.
    local ok, spellID = pcall(function() return read(fn(unit)) end)
    if ok then return spellID end
    return nil
end

local function castHidden(unit)
    local spellID = currentSpell(unit, UnitCastingInfo, 9)
    if spellID == false then spellID = currentSpell(unit, UnitChannelInfo, 8) end
    if spellID == false then return false end
    if spellID == nil then return nil end
    return ask(C_Secrets.ShouldUnitSpellCastBeSecret, unit, spellID)
end

-- Location is context, not proof that a particular restriction is active.
local function contextLine()
    local _, instanceType = GetInstanceInfo()
    if instanceType == "arena" then
        return "In an arena: restrictions can hide values from addons."
    elseif instanceType == "pvp" then
        return "In a battleground: restrictions can hide values from addons."
    elseif instanceType == "raid" then
        return "In a raid: restrictions can hide values from addons."
    elseif instanceType == "party" then
        return "In a dungeon: restrictions can hide values from addons."
    end
    return nil
end

local function hiddenList(unit)
    local hidden, unknown = {}, 0
    local function record(label, result)
        if result == true then
            hidden[#hidden + 1] = label
        elseif result == nil then
            unknown = unknown + 1
        end
    end
    for _, check in ipairs(UNIT_CHECKS) do
        record(check.label, ask(check.fn, unit))
    end
    record("current cast", castHidden(unit))
    if unit ~= "player" then
        record("unit compare", comparisonHidden(unit))
    end
    if isHostileUnit(unit) then
        record("threat", threatHidden(unit))
        record("threat state", threatStateHidden(unit))
    end
    return hidden, unknown
end

local ORANGE = "|cffff9a3c"
local GREY = "|cff888888"
local GREEN = "|cff3cc94a"
local UNKNOWN_API_MSG = "WhyHidden: restriction status unknown. The C_Secrets API is unavailable or could not be queried."

local function boolWord(v)
    if v == true then return ORANGE .. "hidden|r"
    elseif v == false then return GREEN .. "visible|r"
    else return GREY .. "unknown|r" end
end

local function secrecyWord(label)
    if not label then return GREY .. "unknown|r" end
    if label == "NeverSecret" then return GREEN .. label .. "|r" end
    if label == "AlwaysSecret" or label == "ContextuallySecret" then return ORANGE .. label .. "|r" end
    return GREY .. label .. "|r"
end

local function describeUnit(unit, prefix)
    if not UnitExists(unit) then return end
    local ok, name = pcall(UnitName, unit)
    if not ok or not isPublic(name) or type(name) ~= "string" then name = unit end
    local hidden, unknown = hiddenList(unit)
    local summary
    if #hidden == 0 and unknown == 0 then
        summary = GREEN .. "nothing hidden in checked values|r"
    elseif #hidden == 0 then
        summary = GREY .. "unknown (" .. unknown .. ")|r"
    else
        summary = ORANGE .. table.concat(hidden, ", ") .. "|r"
        if unknown > 0 then
            summary = summary .. GREY .. " (+" .. unknown .. " unknown)|r"
        end
    end
    print(prefix .. " " .. name .. ": " .. summary)
end

local function reportGlobal()
    local auras = ask(C_Secrets.ShouldAurasBeSecret)
    local cooldowns = ask(C_Secrets.ShouldCooldownsBeSecret)
    print("  Your auras: " .. boolWord(auras) .. "   action cooldowns: " .. boolWord(cooldowns))
end

-- ---------------------------------------------------------------------------
-- Empirical SecretReturns probe (/whh probe)
-- Strictly read-only: mutating APIs (AddToKnownTargetingList,
-- RemoveFromKnownTargetingList) are excluded by design.

local PROBE_SCHEMA_VERSION = 1
local PROBE_MAX_SNAPSHOTS = 100
local JSON_ARRAY_KEYS = { snapshots = true, returns = true }

local PROBE_APIS = {
    { name = "UnitHealth",                                        kind = "unit" },
    { name = "UnitHealthMissing",                                 kind = "unit" },
    { name = "UnitHealthPercent",                                 kind = "unit" },
    { name = "UnitGetIncomingHeals",                              kind = "unit" },
    { name = "UnitGetTotalAbsorbs",                               kind = "unit" },
    { name = "UnitGetTotalHealAbsorbs",                           kind = "unit" },
    { name = "UnitInRange",                                       kind = "unit" },
    { name = "UnitCastingDuration",                               kind = "unit" },
    { name = "UnitPowerBarTimerInfo",                             kind = "unit_index" },
    { name = "UnitSpellTargetName",                               kind = "unit" },
    { name = "UnitSpellTargetClass",                              kind = "unit" },
    { name = "GetRaidTargetIndex",                                kind = "unit" },
    { name = "PlayerIsSpellTarget",                               kind = "unit" },
    { name = "UnitPercentHealthFromGUID",                         kind = "guid" },
    { name = "ClosestUnitPosition",                               kind = "zero" },
    { name = "ClosestGameObjectPosition",                         kind = "zero" },
    { name = "C_CombatText.GetCurrentEventInfo",                  kind = "none" },
    { name = "C_PvP.GetArenaOpponentSpec",                        kind = "one" },
    { name = "C_SpellDiminish.ShouldTrackSpellDiminishCategory",  kind = "zero_zero" },
}

local function resolveApi(path)
    local cur = _G
    for part in path:gmatch("[^%.]+") do
        if type(cur) ~= "table" then return nil end
        cur = cur[part]
    end
    if type(cur) == "function" then return cur end
    return nil
end

local function safeIsSecret(value)
    if type(issecretvalue) ~= "function" then return nil end
    local ok, res = pcall(issecretvalue, value)
    if ok and type(res) == "boolean" then return res end
    return nil
end

local function safeValueType(value)
    local ok, t = pcall(type, value)
    if ok and type(t) == "string" then return t end
    return "unknown"
end

local function inspectReturns(...)
    local count = select("#", ...)
    local returns = {}
    local anySecret = false
    local anyNonNil = false
    local anyUnknown = false
    for i = 1, count do
        local v = select(i, ...)
        local sec = safeIsSecret(v)
        local vtype = safeValueType(v)
        if sec == true then
            anySecret = true
            anyNonNil = true
        elseif sec == nil then
            anyUnknown = true
            if v ~= nil then anyNonNil = true end
        elseif v ~= nil then
            anyNonNil = true
        end
        returns[#returns + 1] = { index = i, secret = sec, type = vtype }
    end
    if anySecret then
        return { status = "secret", anySecret = true, returns = returns }
    end
    if anyUnknown then
        return { status = "unavailable", anySecret = false, reason = "issecretvalue unavailable", returns = returns }
    end
    if not anyNonNil then
        return { status = "empty", anySecret = false, returns = returns }
    end
    return { status = "plain", anySecret = false, returns = returns }
end

local function probeSingleApi(spec, unitToken, unitGuid)
    if type(issecretvalue) ~= "function" then
        return { status = "unavailable", reason = "issecretvalue missing" }
    end
    local fn = resolveApi(spec.name)
    if not fn then
        return { status = "unavailable", reason = "api missing" }
    end
    local ok, result
    if spec.kind == "unit" then
        ok, result = pcall(function() return inspectReturns(fn(unitToken)) end)
    elseif spec.kind == "unit_index" then
        ok, result = pcall(function() return inspectReturns(fn(unitToken, 1)) end)
    elseif spec.kind == "guid" then
        if not unitGuid then
            return { status = "unavailable", reason = "no public guid" }
        end
        ok, result = pcall(function() return inspectReturns(fn(unitGuid)) end)
    elseif spec.kind == "zero" then
        ok, result = pcall(function() return inspectReturns(fn(0)) end)
    elseif spec.kind == "one" then
        ok, result = pcall(function() return inspectReturns(fn(1)) end)
    elseif spec.kind == "zero_zero" then
        ok, result = pcall(function() return inspectReturns(fn(0, 0)) end)
    else
        ok, result = pcall(function() return inspectReturns(fn()) end)
    end
    if not ok then
        local msg = "error"
        if isPublic(result) then
            local okStr, s = pcall(tostring, result)
            if okStr and type(s) == "string" then msg = s end
        end
        return { status = "error", error = msg }
    end
    return result
end

local function probeClientBuild()
    local info = { version = "unknown", build = "unknown", interface = 0 }
    if type(GetBuildInfo) ~= "function" then return info end
    local ok, version, build, _, toc = pcall(GetBuildInfo)
    if not ok then return info end
    if isPublic(version) and type(version) == "string" then info.version = version end
    if isPublic(build) and (type(build) == "string" or type(build) == "number") then info.build = tostring(build) end
    if isPublic(toc) and type(toc) == "number" then info.interface = toc end
    return info
end

local function probePredicates(unitToken)
    local preds = {}
    if not C_Secrets then return preds end
    local function add(key, val)
        if val ~= nil then preds[key] = val end
    end
    add("HasSecretRestrictions", restrictionStatus())
    add("ShouldAurasBeSecret", ask(C_Secrets.ShouldAurasBeSecret))
    add("ShouldCooldownsBeSecret", ask(C_Secrets.ShouldCooldownsBeSecret))
    for _, check in ipairs(UNIT_CHECKS) do
        add(check.predicate, ask(check.fn, unitToken))
    end
    if unitToken ~= "player" then
        add("ShouldUnitComparisonBeSecret", comparisonHidden(unitToken))
        add("CanCompareUnitTokens", canCompareUnits(unitToken))
    end
    if isHostileUnit(unitToken) then
        add("ShouldUnitThreatValuesBeSecret", threatHidden(unitToken))
        add("ShouldUnitThreatStateBeSecret", threatStateHidden(unitToken))
    end
    return preds
end

local function ensureProbeDB()
    if type(WhyHiddenDB) ~= "table" then WhyHiddenDB = {} end
    WhyHiddenDB.schemaVersion = PROBE_SCHEMA_VERSION
    WhyHiddenDB.addon = "WhyHidden"
    if type(WhyHiddenDB.snapshots) ~= "table" then WhyHiddenDB.snapshots = {} end
    return WhyHiddenDB
end

local function jsonEscape(str)
    return (str:gsub('[%z\1-\31\\"]', function(ch)
        if ch == '"' then return '\\"'
        elseif ch == '\\' then return '\\\\'
        elseif ch == '\b' then return '\\b'
        elseif ch == '\f' then return '\\f'
        elseif ch == '\n' then return '\\n'
        elseif ch == '\r' then return '\\r'
        elseif ch == '\t' then return '\\t'
        end
        return string.format("\\u%04x", ch:byte())
    end))
end

local function isJsonArray(tbl, keyHint)
    local count = 0
    for k in pairs(tbl) do
        if type(k) ~= "number" or k < 1 or math.floor(k) ~= k then
            return false
        end
        count = count + 1
    end
    if count == 0 then
        return keyHint ~= nil and JSON_ARRAY_KEYS[keyHint] == true
    end
    for i = 1, count do
        if tbl[i] == nil then return false end
    end
    return true
end

local function encodeJson(val, keyHint)
    local t = type(val)
    if val == nil then
        return "null"
    elseif t == "boolean" then
        return val and "true" or "false"
    elseif t == "number" then
        if val ~= val or val == math.huge or val == -math.huge then return "null" end
        return tostring(val)
    elseif t == "string" then
        return '"' .. jsonEscape(val) .. '"'
    elseif t == "table" then
        if isJsonArray(val, keyHint) then
            local parts = {}
            for i = 1, #val do
                parts[i] = encodeJson(val[i], nil)
            end
            return "[" .. table.concat(parts, ",") .. "]"
        end
        local keys = {}
        for k in pairs(val) do
            if type(k) == "string" then keys[#keys + 1] = k end
        end
        table.sort(keys)
        local parts = {}
        for _, k in ipairs(keys) do
            parts[#parts + 1] = '"' .. jsonEscape(k) .. '":' .. encodeJson(val[k], k)
        end
        return "{" .. table.concat(parts, ",") .. "}"
    end
    return "null"
end

local function resolveProbeUnit(unitArg)
    if unitArg and unitArg ~= "" then
        if unitArg == "m" or unitArg == "mouse" then return "mouseover" end
        return unitArg
    end
    if type(UnitExists) == "function" then
        if UnitExists("target") then return "target" end
        if UnitExists("mouseover") then return "mouseover" end
    end
    return "player"
end

local function runProbe(unitArg)
    local unitToken = resolveProbeUnit(unitArg)
    local instanceName, instanceType = "", "none"
    if type(GetInstanceInfo) == "function" then
        local ok, iName, iType = pcall(GetInstanceInfo)
        if ok then
            if isPublic(iName) and type(iName) == "string" then instanceName = iName end
            if isPublic(iType) and type(iType) == "string" and iType ~= "" then instanceType = iType end
        end
    end
    local inCombat = false
    if type(InCombatLockdown) == "function" then
        local c = ask(InCombatLockdown)
        if c ~= nil then inCombat = c end
    elseif type(UnitAffectingCombat) == "function" then
        local c = ask(UnitAffectingCombat, "player")
        if c ~= nil then inCombat = c end
    end
    local unitGuid = nil
    local guidFn = resolveApi("UnitGUID")
    if guidFn then
        local ok, g = pcall(guidFn, unitToken)
        if ok and isPublic(g) and type(g) == "string" and g ~= "" then
            unitGuid = g
        end
    end
    local ts = 0
    if type(time) == "function" then
        local ok, now = pcall(time)
        if ok and type(now) == "number" then ts = now end
    end

    local apis = {}
    local counts = { secret = 0, plain = 0, empty = 0, unavailable = 0, error = 0 }
    for _, spec in ipairs(PROBE_APIS) do
        local entry = probeSingleApi(spec, unitToken, unitGuid)
        apis[spec.name] = entry
        counts[entry.status] = (counts[entry.status] or 0) + 1
    end

    local snapshot = {
        timestamp = ts,
        clientBuild = probeClientBuild(),
        context = {
            instanceType = instanceType,
            instanceName = instanceName,
            inCombat = inCombat,
            hasSecretRestrictions = restrictionStatus(),
            unitToken = unitToken,
        },
        predicates = probePredicates(unitToken),
        apis = apis,
    }

    local db = ensureProbeDB()
    db.snapshots[#db.snapshots + 1] = snapshot
    while #db.snapshots > PROBE_MAX_SNAPSHOTS do
        table.remove(db.snapshots, 1)
    end

    print(string.format(
        "WhyHidden probe (%s, %s, combat=%s): %s%d secret|r, %s%d plain|r, %s%d empty, %d unavailable, %d error|r (saved #%d).",
        unitToken,
        instanceType,
        tostring(inCombat),
        ORANGE, counts.secret,
        GREEN, counts.plain,
        GREY, counts.empty, counts.unavailable, counts.error,
        #db.snapshots
    ))
    return snapshot
end

local function exportProbeMatrix()
    local db = ensureProbeDB()
    local payload = {
        schemaVersion = db.schemaVersion,
        addon = db.addon,
        snapshots = db.snapshots,
    }
    local json = encodeJson(payload)
    db.exportedJson = json
    print("WhyHidden probe export (" .. #db.snapshots .. " snapshot(s)):")
    print(json)
    return json
end

local function handleProbeCommand(rest)
    local sub = strlower(strtrim(rest or ""))
    if sub == "export" then
        exportProbeMatrix()
    elseif sub == "clear" then
        local db = ensureProbeDB()
        db.snapshots = {}
        db.exportedJson = nil
        print("WhyHidden: cleared saved probe snapshots.")
    else
        runProbe(sub ~= "" and sub or nil)
    end
end

local function parseSpellID(raw)
    local trimmed = strtrim(raw or "")
    if trimmed == "" then return nil end
    local idStr = trimmed:match("|[Hh]spell:(%d+)") or trimmed:match("^spell:(%d+)$") or trimmed:match("^(%d+)$")
    if not idStr then return nil end
    local id = tonumber(idStr)
    if id and id > 0 then return id end
    return nil
end

local function lookupSpellName(spellID)
    local modern = C_Spell and askWith(C_Spell.GetSpellName, asNonEmptyString, spellID)
    if modern then return modern end
    return askWith(GetSpellInfo, asNonEmptyString, spellID)
end

local function handleSpellCommand(rest)
    local spellID = parseSpellID(rest)
    if not spellID then
        print("WhyHidden: usage: /whh spell <spellID or spell link>")
        return
    end
    if C_Secrets == nil then
        print(UNKNOWN_API_MSG)
        return
    end
    local auraSecret = ask(C_Secrets.ShouldSpellAuraBeSecret, spellID)
    local cdSecret = ask(C_Secrets.ShouldSpellCooldownBeSecret, spellID)
    local auraSecrecy = askSecrecy(C_Secrets.GetSpellAuraSecrecy, spellID)
    local castSecrecy = askSecrecy(C_Secrets.GetSpellCastSecrecy, spellID)
    local cdSecrecy = askSecrecy(C_Secrets.GetSpellCooldownSecrecy, spellID)
    local spellName = lookupSpellName(spellID)
    local header = "WhyHidden spell " .. spellID
    if spellName then header = header .. " (" .. spellName .. ")" end
    print(header .. ":")
    print("  aura: " .. boolWord(auraSecret) .. "   cooldown: " .. boolWord(cdSecret))
    print("  secrecy (aura/cast/cd): " .. secrecyWord(auraSecrecy) .. " / " .. secrecyWord(castSecrecy) .. " / " .. secrecyWord(cdSecrecy))
end

local function report(unitArg)
    local restrictions = restrictionStatus()
    if restrictions ~= true then
        if restrictions == false then
            print("WhyHidden: this client is not hiding anything. (HasSecretRestrictions is false.)")
        else
            print(UNKNOWN_API_MSG)
        end
        return
    end
    print("WhyHidden: secret-value restrictions enabled.")
    local context = contextLine()
    if context then print(GREY .. "  " .. context .. "|r") end
    reportGlobal()
    describeUnit("player", "  You")
    local unit = unitArg == "mouse" and "mouseover" or "target"
    local alt = unit == "mouseover" and "target" or "mouseover"
    if not UnitExists(unit) then unit = alt end
    if not UnitExists(unit) then
        print(GREY .. "  Target or mouse over something, then /whh again.|r")
        return
    end
    describeUnit(unit, "  " .. (unit == "mouseover" and "Mouseover" or "Target"))
end

SLASH_WHYHIDDEN1 = "/whh"
SLASH_WHYHIDDEN2 = "/whyhidden"
SlashCmdList.WHYHIDDEN = function(msg)
    local raw = strtrim(msg or "")
    local arg = strlower(raw)
    if arg == "help" or arg == "?" then
        print("WhyHidden: /whh reports your target (or mouseover if no target).")
        print("  /whh mouse (or /whh m) prefers mouseover; /whh spell <id>; /whh probe snapshots APIs; /whyhidden is an alias.")
        print("  Hidden values stay hidden; unavailable queries are reported as unknown.")
        return
    end
    if arg == "spell" or arg:sub(1, 6) == "spell " then
        handleSpellCommand(raw:sub(6))
        return
    end
    if arg == "probe" or arg:sub(1, 6) == "probe " then
        handleProbeCommand(arg:sub(6))
        return
    end
    report((arg == "mouse" or arg == "m") and "mouse" or nil)
end

-- Tooltip: one quiet line, only when something is actually hidden for that unit.
-- Tooltips that say nothing new are noise; this stays silent on visible values.
local function annotateTooltip(self)
    if self ~= GameTooltip then return end
    if restrictionStatus() ~= true then return end
    local ok, _, unit = pcall(self.GetUnit, self)
    if not ok or not isPublic(unit) or type(unit) ~= "string" or not UnitExists(unit) then return end
    local hidden, unknown = hiddenList(unit)
    if #hidden > 0 then
        local summary = "Hidden: " .. table.concat(hidden, ", ")
        if unknown > 0 then summary = summary .. " (+" .. unknown .. " unknown)" end
        self:AddLine(summary, 1, 0.6, 0.24, true)
        local _, instanceType = GetInstanceInfo()
        local where = instanceType == "arena" and " · arena"
            or instanceType == "pvp" and " · battleground"
            or instanceType == "raid" and " · raid"
            or instanceType == "party" and " · dungeon"
            or ""
        self:AddLine("WhyHidden" .. where, 0.53, 0.53, 0.53)
    end
end

-- Modern clients removed OnTooltipSetUnit. Register only one path so clients
-- exposing both APIs do not get duplicate annotations.
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall
    and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, annotateTooltip)
elseif GameTooltip.HasScript and GameTooltip:HasScript("OnTooltipSetUnit") then
    GameTooltip:HookScript("OnTooltipSetUnit", annotateTooltip)
end

-- A client without C_Secrets (Classic flavours) never reaches any of the above in a
-- meaningful way, and the hooks are cheap no-ops when restrictions are off.
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(self, event)
    self:UnregisterEvent(event)
    if C_Secrets == nil then return end
    if restrictionStatus() == true then
        print("WhyHidden: secret-value restrictions enabled. " .. GREY .. "/whh|r to ask what is hidden.")
    end
end)
