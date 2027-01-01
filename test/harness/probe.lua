-- Probe harness tests: read-only /whh probe, SavedVariables persistence, JSON export.

local function probeExpect(cond, msg)
    if not cond then error("PROBE ASSERT FAILED: " .. msg, 0) end
end

-- Mutating SecretReturns APIs must NEVER be invoked by /whh probe.
C_CombatAudioAlert = {
    AddToKnownTargetingList = function() error("mutating API AddToKnownTargetingList must not be called") end,
    RemoveFromKnownTargetingList = function() error("mutating API RemoveFromKnownTargetingList must not be called") end,
}

GetBuildInfo = function() return "12.1.7", "71423", "Dec 20 2026", 120107 end
InCombatLockdown = function() return true end
time = function() return 1734700000 end
UnitGUID = function(u)
    if u == "target" then return "Creature-0-1-2-3-4-0000000001" end
    if u == "player" then return "Player-1234-00000001" end
    return nil
end

-- Configure mixed empirical outcomes across read-only SecretReturns APIs.
UnitHealth = function(u)
    if u == "player" then return 50000 end
    return SECRET_VALUE
end
UnitHealthMissing = function() error('bad "quote" \\ \n error') end
UnitHealthPercent = function() error(SECRET_VALUE) end
UnitGetIncomingHeals = function() return 0 end
UnitGetTotalAbsorbs = function() return SECRET_VALUE end
UnitGetTotalHealAbsorbs = function() return nil end
UnitInRange = function() return true, true end
UnitCastingDuration = function() return nil end
UnitPowerBarTimerInfo = function(_, idx)
    probeExpect(idx == 1, "UnitPowerBarTimerInfo expected index 1")
    return 10, 20, 1, 2
end
UnitSpellTargetName = function() return SECRET_VALUE end
UnitSpellTargetClass = function() return "MAGE" end
GetRaidTargetIndex = function() return 8 end
PlayerIsSpellTarget = function() return false end
UnitPercentHealthFromGUID = function(guid)
    probeExpect(type(guid) == "string", "UnitPercentHealthFromGUID expected public guid")
    return SECRET_VALUE
end
ClosestUnitPosition = nil
ClosestGameObjectPosition = function() return 1.5, 2.5, 10.0 end
C_CombatText = {
    GetCurrentEventInfo = function() return nil end,
}
C_PvP = {
    GetArenaOpponentSpec = function(idx)
        probeExpect(idx == 1, "GetArenaOpponentSpec expected index 1")
        return 62, 2
    end,
}
C_SpellDiminish = {
    ShouldTrackSpellDiminishCategory = function() return true end,
}

INSTANCE_TYPE = "arena"
GetInstanceInfo = function() return 'Nagrand "Arena"', INSTANCE_TYPE end
SECRETS.mode = "all"
UNITS.target = { name = "Bogbeast", exists = true, hostile = true, casting = nil }
UNITS.mouseover = { name = "Lurker", exists = true, hostile = true, casting = nil }

-- 1. Basic /whh probe on default unit (target)
WhyHiddenDB = nil
OUT = {}
SlashCmdList.WHYHIDDEN("probe")
probeExpect(type(WhyHiddenDB) == "table", "WhyHiddenDB not initialized")
probeExpect(WhyHiddenDB.schemaVersion == 1, "schemaVersion must be 1")
probeExpect(WhyHiddenDB.addon == "WhyHidden", "addon field mismatch")
probeExpect(#WhyHiddenDB.snapshots == 1, "expected 1 snapshot, got " .. tostring(#WhyHiddenDB.snapshots))

local snap = WhyHiddenDB.snapshots[1]
probeExpect(snap.timestamp == 1734700000, "timestamp mismatch")
probeExpect(snap.clientBuild.version == "12.1.7", "build version mismatch")
probeExpect(snap.clientBuild.build == "71423", "build number mismatch")
probeExpect(snap.clientBuild.interface == 120107, "interface mismatch")
probeExpect(snap.context.instanceType == "arena", "instanceType mismatch")
probeExpect(snap.context.instanceName == 'Nagrand "Arena"', "instanceName mismatch")
probeExpect(snap.context.inCombat == true, "inCombat mismatch")
probeExpect(snap.context.hasSecretRestrictions == true, "hasSecretRestrictions mismatch")
probeExpect(snap.context.unitToken == "target", "default unitToken should be target")
probeExpect(snap.predicates.ShouldAurasBeSecret == true, "predicate ShouldAurasBeSecret missing")
probeExpect(snap.predicates.ShouldUnitThreatValuesBeSecret == true, "threat predicate missing for hostile")
probeExpect(snap.predicates.ShouldUnitThreatStateBeSecret == true, "threat state predicate missing for hostile")
probeExpect(snap.predicates.ShouldUnitComparisonBeSecret == true, "unit comparison predicate missing for non-player")
probeExpect(snap.predicates.CanCompareUnitTokens == false, "CanCompareUnitTokens missing for non-player")

-- Verify API classifications
probeExpect(snap.apis.UnitHealth.status == "secret" and snap.apis.UnitHealth.anySecret == true, "UnitHealth should be secret")
probeExpect(snap.apis.UnitHealth.returns[1].secret == true, "UnitHealth return[1] should be secret")
probeExpect(snap.apis.UnitInRange.status == "plain" and snap.apis.UnitInRange.anySecret == false, "UnitInRange should be plain")
probeExpect(#snap.apis.UnitInRange.returns == 2, "UnitInRange should capture 2 return slots")
probeExpect(snap.apis.UnitGetTotalHealAbsorbs.status == "empty", "nil-only return should be empty, not plain")
probeExpect(snap.apis["C_CombatText.GetCurrentEventInfo"].status == "empty", "nil event info should be empty")
probeExpect(snap.apis.ClosestUnitPosition.status == "unavailable", "missing API should be unavailable")
probeExpect(snap.apis.UnitHealthMissing.status == "error", "throwing API should be error")
probeExpect(snap.apis.UnitHealthPercent.status == "error" and snap.apis.UnitHealthPercent.error == "error", "secret error should not crash")
probeExpect(snap.apis.UnitPercentHealthFromGUID.status == "secret", "GUID API should probe when guid is public")
probeExpect(snap.apis["C_CombatAudioAlert.AddToKnownTargetingList"] == nil, "mutating API must not be in matrix")

-- Check balanced color codes on summary line
probeExpect(#OUT == 1, "probe should print 1 summary line")
do
    local opens = select(2, OUT[1]:gsub("|cff", ""))
    local closes = select(2, OUT[1]:gsub("|r", ""))
    probeExpect(opens == closes, "unbalanced color codes in probe summary: " .. OUT[1])
end

-- 2. Explicit unit argument: /whh probe player (UnitHealth plain on player)
OUT = {}
SlashCmdList.WHYHIDDEN("probe player")
probeExpect(#WhyHiddenDB.snapshots == 2, "second snapshot not appended")
local snap2 = WhyHiddenDB.snapshots[2]
probeExpect(snap2.context.unitToken == "player", "explicit unitToken not applied")
probeExpect(snap2.apis.UnitHealth.status == "plain", "player UnitHealth should be plain")
probeExpect(snap2.predicates.ShouldUnitComparisonBeSecret == nil, "player must not record ShouldUnitComparisonBeSecret")
probeExpect(snap2.predicates.CanCompareUnitTokens == nil, "player must not record CanCompareUnitTokens")
probeExpect(snap2.predicates.ShouldUnitThreatStateBeSecret == nil, "player must not record ShouldUnitThreatStateBeSecret")

-- 3. Secret GUID degrades UnitPercentHealthFromGUID to unavailable without crashing
local savedGuid = UnitGUID
UnitGUID = function() return SECRET_VALUE end
OUT = {}
SlashCmdList.WHYHIDDEN("probe mouse")
local snap3 = WhyHiddenDB.snapshots[3]
probeExpect(snap3.context.unitToken == "mouseover", "mouse alias should resolve to mouseover")
probeExpect(snap3.apis.UnitPercentHealthFromGUID.status == "unavailable", "secret guid must degrade to unavailable")
probeExpect(snap3.predicates.ShouldUnitComparisonBeSecret == true, "mouseover should record ShouldUnitComparisonBeSecret")
probeExpect(snap3.predicates.CanCompareUnitTokens == false, "mouseover should record CanCompareUnitTokens")
UnitGUID = savedGuid

-- Missing 12.1.7 unit predicates degrade cleanly without throwing and stay schemaVersion 1.
local savedThreatState = C_Secrets.ShouldUnitThreatStateBeSecret
local savedCompare = C_Secrets.ShouldUnitComparisonBeSecret
local savedCanCompare = C_Secrets.CanCompareUnitTokens
C_Secrets.ShouldUnitThreatStateBeSecret = nil
C_Secrets.ShouldUnitComparisonBeSecret = nil
C_Secrets.CanCompareUnitTokens = nil
OUT = {}
SlashCmdList.WHYHIDDEN("probe target")
local snapLegacy = WhyHiddenDB.snapshots[#WhyHiddenDB.snapshots]
probeExpect(snapLegacy.predicates.ShouldUnitThreatStateBeSecret == nil, "missing threat state must be omitted")
probeExpect(snapLegacy.predicates.ShouldUnitComparisonBeSecret == nil, "missing comparison must be omitted")
probeExpect(snapLegacy.predicates.CanCompareUnitTokens == nil, "missing CanCompareUnitTokens must be omitted")
probeExpect(WhyHiddenDB.schemaVersion == 1, "schemaVersion must remain 1")
table.remove(WhyHiddenDB.snapshots, #WhyHiddenDB.snapshots)
C_Secrets.ShouldUnitThreatStateBeSecret = savedThreatState
C_Secrets.ShouldUnitComparisonBeSecret = savedCompare
C_Secrets.CanCompareUnitTokens = savedCanCompare

-- 4. /whh probe export produces JSON and stores it in SavedVariables
OUT = {}
SlashCmdList.WHYHIDDEN("probe export")
probeExpect(type(WhyHiddenDB.exportedJson) == "string" and #WhyHiddenDB.exportedJson > 20, "exportedJson missing")
PROBE_EXPORT_JSON = WhyHiddenDB.exportedJson

-- 5. Missing issecretvalue must never report plain
local savedIsSecret = issecretvalue
issecretvalue = nil
OUT = {}
SlashCmdList.WHYHIDDEN("probe player")
local snapNoHelper = WhyHiddenDB.snapshots[#WhyHiddenDB.snapshots]
probeExpect(snapNoHelper.apis.UnitInRange.status == "unavailable", "missing issecretvalue must report unavailable")
issecretvalue = savedIsSecret

-- 6. /whh probe clear resets snapshots and empty export has array snapshots:[]
OUT = {}
SlashCmdList.WHYHIDDEN("probe clear")
probeExpect(#WhyHiddenDB.snapshots == 0, "probe clear did not empty snapshots")
OUT = {}
SlashCmdList.WHYHIDDEN("probe export")
PROBE_EMPTY_EXPORT_JSON = WhyHiddenDB.exportedJson
