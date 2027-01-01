-- Review regressions: strict API arguments and conservative handling of secrets.
local function outputContains(text)
    return table.concat(OUT, "\n"):find(text, 1, true) ~= nil
end

local function runReport(arg)
    OUT = {}
    SlashCmdList.WHYHIDDEN(arg or "")
end

-- Cast takes precedence, and does not query channel information unnecessarily.
local savedTarget = UNITS.target
local savedCasting, savedChannel = UnitCastingInfo, UnitChannelInfo
UNITS.target = { name = "Caster", exists = true, hostile = true, casting = 321, channel = 654 }
UnitChannelInfo = function() error("channel queried while already casting") end
runReport()
expect(outputContains("Target Caster:") and outputContains("current cast"), "cast precedence lost")
expect(not outputContains("unknown"), "valid cast or predicate arguments degraded to unknown")
UnitChannelInfo = savedChannel

-- Name reads may return a secret, nil, or an error. Never stringify secrets.
local savedName = UnitName
for _, readName in ipairs({
    function() return SECRET_VALUE end,
    function() return nil end,
    function() error("name unavailable") end,
}) do
    UnitName = readName
    runReport()
    expect(outputContains("Target target:"), "unreadable name did not fall back to unit token")
end
UnitName = savedName

-- Hidden cast metadata is not inspected or forwarded to predicate APIs.
SECRETS.mode = "none"
for _, readCast in ipairs({
    function() return SECRET_VALUE end,
    function() return "Cast", nil, nil, nil, nil, nil, nil, nil, SECRET_VALUE end,
    function() return "Cast" end,
    function() error("cast API unavailable") end,
}) do
    UnitCastingInfo = readCast
    runReport()
    expect(outputContains("Target Caster: |cff888888unknown (1)"), "unreadable cast must be unknown")
end
UnitCastingInfo = function() return nil end
UnitChannelInfo = function() return "Channel", nil, nil, nil, nil, nil, nil, SECRET_VALUE end
runReport()
expect(outputContains("Target Caster: |cff888888unknown (1)"), "unreadable channel must be unknown")
UnitCastingInfo, UnitChannelInfo = savedCasting, savedChannel
UNITS.target = savedTarget

-- Missing and non-boolean predicates are unknown, never implicitly visible.
local savedStats = C_Secrets.ShouldUnitStatsBeSecret
for _, predicate in ipairs({
    function() return SECRET_VALUE end,
    function() return "true" end,
    function() return nil end,
}) do
    C_Secrets.ShouldUnitStatsBeSecret = predicate
    runReport()
    expect(outputContains("unknown (1)"), "invalid predicate result was not counted as unknown")
end
C_Secrets.ShouldUnitStatsBeSecret = nil
runReport()
expect(outputContains("unknown (1)"), "missing predicate was not counted as unknown")
C_Secrets.ShouldUnitStatsBeSecret = savedStats

-- Build support is tri-state. Missing/failed queries must not claim visibility.
local savedRestrictions = C_Secrets.HasSecretRestrictions
for _, predicate in ipairs({
    function() error("restriction API unavailable") end,
    function() return nil end,
    function() return "true" end,
    function() return SECRET_VALUE end,
}) do
    C_Secrets.HasSecretRestrictions = predicate
    runReport()
    expect(#OUT == 1 and outputContains("restriction status unknown"), "restriction failure reported as visible")
    OUT = {}
    EVENT_SCRIPTS.OnEvent(dummyFrame, "PLAYER_LOGIN")
    expect(#OUT == 0, "unknown restriction status produced login banner")
    if tooltipCallback then
        TOOLTIP_LINES = {}
        tooltipCallback(GameTooltip)
        expect(#TOOLTIP_LINES == 0, "unknown restriction status annotated tooltip")
    end
end
C_Secrets.HasSecretRestrictions = nil
runReport()
expect(outputContains("restriction status unknown"), "missing restriction function reported as visible")
C_Secrets.HasSecretRestrictions = savedRestrictions
local savedSecrets = C_Secrets
C_Secrets = nil
runReport()
expect(outputContains("restriction status unknown"), "missing C_Secrets reported as visible")
SlashCmdList.WHYHIDDEN("help")
expect(outputContains("/whh mouse"), "help unavailable without C_Secrets")
C_Secrets = savedSecrets

-- Help and whitespace/case normalization work without changing report defaults.
runReport("  HeLP  ")
expect(#OUT == 3 and outputContains("/whh mouse") and outputContains("/whh spell"), "help command not normalized")
runReport("?")
expect(#OUT == 3 and outputContains("/whyhidden"), "help shorthand missing")
runReport("  MoUsE  ")
expect(outputContains("Mouseover Lurker:"), "mouse command not normalized")

-- Context is location, not proof of an active encounter.
for _, context in ipairs({
    { "arena", "In an arena:" }, { "pvp", "In a battleground:" },
    { "raid", "In a raid:" }, { "party", "In a dungeon:" },
}) do
    INSTANCE_TYPE = context[1]
    runReport()
    expect(outputContains(context[2]), "missing context for " .. context[1])
end
INSTANCE_TYPE = "none"
runReport()
expect(not outputContains("In a"), "open world received instance context")
INSTANCE_TYPE = "arena"

-- Older clients may have no issecretvalue helper, but public values still work.
local savedIsSecret = issecretvalue
issecretvalue = nil
runReport()
expect(outputContains("nothing hidden"), "public values failed without issecretvalue")
issecretvalue = savedIsSecret

if tooltipCallback then
    CURRENT_UNIT = "target"
    local savedGetUnit = GameTooltip.GetUnit
    for _, getUnit in ipairs({
        function() error("tooltip unit unavailable") end,
        function() return "Name", SECRET_VALUE end,
        function() return "Name", "missingunit" end,
    }) do
        GameTooltip.GetUnit = getUnit
        TOOLTIP_LINES = {}
        tooltipCallback(GameTooltip)
        expect(#TOOLTIP_LINES == 0, "invalid tooltip unit was annotated")
    end
    GameTooltip.GetUnit = savedGetUnit
    SECRETS.mode = "break"
    TOOLTIP_LINES = {}
    tooltipCallback(GameTooltip)
    expect(TOOLTIP_LINES[1]:find("(+1 unknown)", 1, true), "partial tooltip query failure not disclosed")

    -- Older clients lacking new unit predicates stay silent when nothing is hidden.
    local savedThreatState = C_Secrets.ShouldUnitThreatStateBeSecret
    local savedCompare = C_Secrets.ShouldUnitComparisonBeSecret
    C_Secrets.ShouldUnitThreatStateBeSecret = nil
    C_Secrets.ShouldUnitComparisonBeSecret = nil
    SECRETS.mode = "none"
    TOOLTIP_LINES = {}
    tooltipCallback(GameTooltip)
    expect(#TOOLTIP_LINES == 0, "missing 12.1.7 predicates added tooltip noise when visible")
    C_Secrets.ShouldUnitThreatStateBeSecret = savedThreatState
    C_Secrets.ShouldUnitComparisonBeSecret = savedCompare
end

-- Per-spell inspection (/whh spell <spellID or link>)
local function assertBalancedColors()
    for _, l in ipairs(OUT) do
        local opens = select(2, l:gsub("|cff", ""))
        local closes = select(2, l:gsub("|r", ""))
        expect(opens == closes, "unbalanced colors in spell output: " .. l)
    end
end

local savedEnum = Enum
local savedCSpell = C_Spell
local savedGetSpellInfo = GetSpellInfo
local savedSpellFns = {
    aura = C_Secrets.ShouldSpellAuraBeSecret,
    cd = C_Secrets.ShouldSpellCooldownBeSecret,
    auraS = C_Secrets.GetSpellAuraSecrecy,
    castS = C_Secrets.GetSpellCastSecrecy,
    cdS = C_Secrets.GetSpellCooldownSecrecy,
}

-- Invalid / missing arguments print usage even before checking C_Secrets.
for _, badArg in ipairs({ "spell", "spell   ", "spell foo", "spell 0", "spell -5", "spell 116 extra", "spell |Hspell:0:0|h[Bad]|h", "spell foo spell:116 bar", "spell 116.5" }) do
    runReport(badArg)
    expect(#OUT == 1 and outputContains("usage: /whh spell <spellID or spell link>"), "bad spell arg accepted: " .. badArg)
end

-- C_Secrets nil prints the standard unavailable message.
savedSecrets = C_Secrets
C_Secrets = nil
runReport("spell 116")
expect(#OUT == 1 and outputContains("restriction status unknown"), "missing C_Secrets did not report unavailable for /whh spell")
C_Secrets = savedSecrets

-- Full 12.1.7 surface with Enum.SecrecyLevel and C_Spell.GetSpellName.
Enum = { TooltipDataType = savedEnum and savedEnum.TooltipDataType, SecrecyLevel = { NeverSecret = 0, AlwaysSecret = 1, ContextuallySecret = 2 } }
C_Spell = { GetSpellName = function(id) return id == 116 and "Frostbolt" or nil end }
GetSpellInfo = nil
C_Secrets.ShouldSpellAuraBeSecret = function(id) expect(id == 116, "wrong spellID") return false end
C_Secrets.ShouldSpellCooldownBeSecret = function(id) expect(id == 116, "wrong spellID") return true end
C_Secrets.GetSpellAuraSecrecy = function() return 0 end
C_Secrets.GetSpellCastSecrecy = function() return 1 end
C_Secrets.GetSpellCooldownSecrecy = function() return 2 end

runReport("spell 116")
expect(#OUT == 3, "expected 3 lines from /whh spell 116, got " .. #OUT)
expect(outputContains("WhyHidden spell 116 (Frostbolt):"), "spell header missing name")
expect(outputContains("aura:") and outputContains("visible") and outputContains("cooldown:") and outputContains("hidden"), "spell bool flags wrong")
expect(outputContains("NeverSecret") and outputContains("AlwaysSecret") and outputContains("ContextuallySecret"), "spell secrecy enum names missing")
assertBalancedColors()

-- Hyperlink parsing and case normalization.
runReport("  SPELL  |cff71d5ff|Hspell:116:0|h[Frostbolt]|h|r ")
expect(outputContains("WhyHidden spell 116 (Frostbolt):"), "spell hyperlink did not parse id 116")
assertBalancedColors()
runReport("spell spell:116")
expect(outputContains("WhyHidden spell 116 (Frostbolt):"), "spell:116 form did not parse")

-- Without Enum.SecrecyLevel or optional GetSpell*Secrecy methods, degrade cleanly without throwing.
Enum = nil
C_Spell = nil
GetSpellInfo = function(id) return id == 116 and "Frostbolt Legacy" or nil end
C_Secrets.GetSpellAuraSecrecy = nil
C_Secrets.GetSpellCooldownSecrecy = nil
runReport("spell 116")
expect(outputContains("WhyHidden spell 116 (Frostbolt Legacy):"), "GetSpellInfo fallback failed")
expect(outputContains("secrecy (aura/cast/cd): |cff888888unknown|r / |cff8888881|r / |cff888888unknown|r"), "numeric fallback or nil secrecy failed")
assertBalancedColors()

-- Secret returns, errors, empty string, and non-boolean/wrong-type returns degrade to unknown; secret name omitted.
C_Spell = { GetSpellName = function() return SECRET_VALUE end }
GetSpellInfo = function() return SECRET_VALUE end
C_Secrets.ShouldSpellAuraBeSecret = function() return SECRET_VALUE end
C_Secrets.ShouldSpellCooldownBeSecret = function() error("boom") end
C_Secrets.GetSpellAuraSecrecy = function() return SECRET_VALUE end
C_Secrets.GetSpellCastSecrecy = function() return "" end
C_Secrets.GetSpellCooldownSecrecy = function() error("boom") end
runReport("spell 116")
expect(outputContains("WhyHidden spell 116:"), "secret spell name was not omitted")
expect(not outputContains("visible") and not outputContains("hidden"), "secret spell flags leaked as visible/hidden")
assertBalancedColors()
local _, unknownCount = table.concat(OUT, "\n"):gsub("unknown", "")
expect(unknownCount == 5, "expected 5 unknown spell fields, got " .. unknownCount)

-- Wrong-type numeric/bool secrecy degrades to unknown; string secrecy return works directly.
C_Secrets.GetSpellCastSecrecy = function() return true end
runReport("spell 116")
local _, boolSecrecyUnknown = table.concat(OUT, "\n"):gsub("unknown", "")
expect(boolSecrecyUnknown == 5, "boolean secrecy value must degrade to unknown")
C_Secrets.GetSpellCastSecrecy = function() return "AlwaysSecret" end
runReport("spell 116")
expect(outputContains("AlwaysSecret"), "string secrecy value not shown")
assertBalancedColors()

Enum = savedEnum
C_Spell = savedCSpell
GetSpellInfo = savedGetSpellInfo
C_Secrets.ShouldSpellAuraBeSecret = savedSpellFns.aura
C_Secrets.ShouldSpellCooldownBeSecret = savedSpellFns.cd
C_Secrets.GetSpellAuraSecrecy = savedSpellFns.auraS
C_Secrets.GetSpellCastSecrecy = savedSpellFns.castS
C_Secrets.GetSpellCooldownSecrecy = savedSpellFns.cdS

io.write("ALL CHECKS PASSED (" .. TOOLTIP_MODE .. ", " .. assertions .. " assertions)\n")
