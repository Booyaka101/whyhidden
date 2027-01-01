# Changelog

## 0.5.0

- Add Patch 12.1.7 (`120107`) interface compatibility to `WhyHidden.toc` alongside `16001`, `120100`, and `120105`.
- Add read-only, `pcall` and `issecretvalue`-guarded checks for `C_Secrets.ShouldUnitThreatStateBeSecret` (`threat state` on hostile units) and `C_Secrets.ShouldUnitComparisonBeSecret` (`unit compare` on non-player units), and record both plus `CanCompareUnitTokens` in `/whh probe` snapshots.
- Add `/whh spell <spellID or spell link>` to inspect `ShouldSpellAuraBeSecret`, `ShouldSpellCooldownBeSecret`, `GetSpellAuraSecrecy`, `GetSpellCastSecrecy`, and `GetSpellCooldownSecrecy`, mapping `Enum.SecrecyLevel` names when available and degrading missing or secret results to `unknown`.
- Bump CI actions in `.github/workflows/ci.yml` to `@v5`.

## 0.4.0

- Add read-only `/whh probe [unit]` command to snapshot `issecretvalue()` results across read-only `SecretReturns` APIs, tagged by client build, instance type, combat state, unit token, and `C_Secrets` predicates.
- Persist bounded probe snapshots in `WhyHiddenDB` (`SavedVariables`).
- Add `/whh probe export` (deterministic `schemaVersion: 1` JSON stored in `WhyHiddenDB.exportedJson` and printed) and `/whh probe clear`.

## 0.3.4

- Support modern `TooltipDataProcessor.AddTooltipPostCall` unit tooltips with single-path registration.
- Harden secret-value handling for unit names, cast metadata, and tri-state restriction checks.
