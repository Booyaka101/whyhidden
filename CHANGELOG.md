# Changelog

## 0.4.0

- Add read-only `/whh probe [unit]` command to snapshot `issecretvalue()` results across read-only `SecretReturns` APIs, tagged by client build, instance type, combat state, unit token, and `C_Secrets` predicates.
- Persist bounded probe snapshots in `WhyHiddenDB` (`SavedVariables`).
- Add `/whh probe export` (deterministic `schemaVersion: 1` JSON stored in `WhyHiddenDB.exportedJson` and printed) and `/whh probe clear`.

## 0.3.4

- Support modern `TooltipDataProcessor.AddTooltipPostCall` unit tooltips with single-path registration.
- Harden secret-value handling for unit names, cast metadata, and tri-state restriction checks.
