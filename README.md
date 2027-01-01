<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/assets/banner-dark.svg" />
    <source media="(prefers-color-scheme: light)" srcset=".github/assets/banner-light.svg" />
    <img alt="WhyHidden: Shows which values the WoW client is hiding from addons right now, and why." src=".github/assets/banner-light.svg" width="100%" />
  </picture>
</p>

<p align="center">
  <a href="#quick-start"><picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/assets/btn-1-dark.svg" />
    <source media="(prefers-color-scheme: light)" srcset=".github/assets/btn-1-light.svg" />
    <img alt="Install Addon" src=".github/assets/btn-1-light.svg" height="34" />
  </picture></a>&nbsp;
  <a href="https://github.com/Booyaka101/whyhidden/releases/latest"><picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/assets/btn-2-dark.svg" />
    <source media="(prefers-color-scheme: light)" srcset=".github/assets/btn-2-light.svg" />
    <img alt="Release v0.5.0" src=".github/assets/btn-2-light.svg" height="34" />
  </picture></a>&nbsp;
  <a href="https://www.curseforge.com/wow/addons/whyhidden"><picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/assets/btn-3-dark.svg" />
    <source media="(prefers-color-scheme: light)" srcset=".github/assets/btn-3-light.svg" />
    <img alt="CurseForge" src=".github/assets/btn-3-light.svg" height="34" />
  </picture></a>
</p>

<p align="center">
  <a href="https://github.com/Booyaka101/whyhidden/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/Booyaka101/whyhidden?style=flat-square&amp;label=release&amp;labelColor=181816&amp;color=c24d2c" /></a>
  <a href="https://github.com/Booyaka101/whyhidden/actions/workflows/ci.yml"><img alt="CI status" src="https://img.shields.io/github/actions/workflow/status/Booyaka101/whyhidden/ci.yml?branch=main&amp;style=flat-square&amp;label=ci&amp;labelColor=181816&amp;color=1f6f4a" /></a>
  <img alt="WoW clients" src="https://img.shields.io/badge/WoW-16001%20%7C%2012.1.0%20%7C%2012.1.5%20%7C%2012.1.7-5c5a54?style=flat-square&amp;labelColor=181816" />
  <a href="https://www.curseforge.com/wow/addons/whyhidden"><img alt="CurseForge project 1731223" src="https://img.shields.io/badge/CurseForge-1731223-c24d2c?style=flat-square&amp;labelColor=181816" /></a>
  <a href="LICENSE"><img alt="MIT license" src="https://img.shields.io/github/license/Booyaka101/whyhidden?style=flat-square&amp;label=license&amp;labelColor=181816&amp;color=5c5a54" /></a>
</p>

<p align="center">
  <a href="#quick-start">Quick Start</a>&nbsp;&middot;&nbsp;<a href="#pipeline">Pipeline</a>&nbsp;&middot;&nbsp;<a href="#commands">Commands</a>&nbsp;&middot;&nbsp;<a href="#telemetry">Telemetry</a>&nbsp;&middot;&nbsp;<a href="#reference">Reference</a>&nbsp;&middot;&nbsp;<a href="#support">Support</a>
</p>

A small addon for the WoW Forever and Midnight clients that answers one question: **why is that a "?"** The modern client hands addons *secret values* during restricted content (arenas, battlegrounds, enclosed encounters), so health, names, casting, auras, cooldowns, and threat come back hidden. WhyHidden reads the client's own `C_Secrets` predicate API and reports which checked categories are hidden for whatever you point it at. It cannot reveal hidden values and does not try. It explains them.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/assets/demo-dark.svg" />
    <source media="(prefers-color-scheme: light)" srcset=".github/assets/demo-light.svg" />
    <img alt="WhyHidden in-game chat example" src=".github/assets/demo-light.svg" width="100%" />
  </picture>
</p>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/divider-dark.svg" />
  <source media="(prefers-color-scheme: light)" srcset=".github/assets/divider-light.svg" />
  <img alt="" src=".github/assets/divider-light.svg" width="100%" />
</picture>

## Quick Start

Drop the `WhyHidden` folder into `Interface\AddOns\` and log in. Or install from [CurseForge](https://www.curseforge.com/wow/addons/whyhidden) (project ID `1731223`) or the [latest GitHub release](https://github.com/Booyaka101/whyhidden/releases/latest).

- **Mouse over any unit:** when at least one checked category is hidden, the tooltip gains one line (`Hidden: max health, stats`) with the context tagged below (`WhyHidden · arena`). When nothing is hidden the tooltip stays unchanged.
- **Run `/whh`:** prints your context (arena, battleground, raid, dungeon), whether your auras and action cooldowns are hidden, and a per-value breakdown for you and your target.
- **Run `/whh help`:** shows command usage without needing `C_Secrets`.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/divider-dark.svg" />
  <source media="(prefers-color-scheme: light)" srcset=".github/assets/divider-light.svg" />
  <img alt="" src=".github/assets/divider-light.svg" width="100%" />
</picture>

## Pipeline

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/assets/pipeline-dark.svg" />
    <source media="(prefers-color-scheme: light)" srcset=".github/assets/pipeline-light.svg" />
    <img alt="WhyHidden architecture pipeline" src=".github/assets/pipeline-light.svg" width="100%" />
  </picture>
</p>

Every `C_Secrets` call and read-only probe is wrapped in `pcall` and guarded with `issecretvalue()`. Values that cannot be queried (the API is new and the Forever beta moves) degrade to `unknown` rather than throwing or guessing. Mutating APIs (`AddToKnownTargetingList`, `RemoveFromKnownTargetingList`) are excluded by design.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/divider-dark.svg" />
  <source media="(prefers-color-scheme: light)" srcset=".github/assets/divider-light.svg" />
  <img alt="" src=".github/assets/divider-light.svg" width="100%" />
</picture>

## Commands

| Command | Behavior |
| :--- | :--- |
| `/whh` | Prints restriction status, instance context, global aura/cooldown flags, and per-value breakdowns for you and your target (falls back to mouseover). `/whyhidden` is an alias. |
| `/whh mouse` (`/whh m`) | Reports the mouseover unit instead, falling back to your target when there is none. A spell being cast or channelled counts as `current cast`. |
| `/whh spell <id\|link>` | Queries per-spell aura/cooldown secrecy flags and aura/cast/cooldown `SecrecyLevel` values for a numeric spell ID or shift-clicked spell link. |
| `/whh probe [unit]` | Runs a read-only, `pcall`-wrapped `issecretvalue()` probe across 19 `SecretReturns` APIs, tags the snapshot by `(clientBuild, instanceType, inCombat, unitToken)`, and appends it to `WhyHiddenDB` (`SavedVariables`). |
| `/whh probe export` | Serializes `WhyHiddenDB` snapshots to deterministic JSON (`schemaVersion: 1`) in `WhyHiddenDB.exportedJson` and prints it for `wow-secret-lint --probe-matrix` and `wow-addon-sim --capture`. |
| `/whh probe clear` | Clears saved probe snapshots and `WhyHiddenDB.exportedJson`. |
| `/whh help` (`/whh ?`) | Prints command usage without needing `C_Secrets`. |

```diff
# Tooltip stays untouched when nothing checked is hidden
  Arena Opponent
  Level 80

# Tooltip adds one quiet line only when at least one category is hidden
+ Hidden: max health, stats
+ WhyHidden · arena
```

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/divider-dark.svg" />
  <source media="(prefers-color-scheme: light)" srcset=".github/assets/divider-light.svg" />
  <img alt="" src=".github/assets/divider-light.svg" width="100%" />
</picture>

## Telemetry

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/assets/metrics-dark.svg" />
    <source media="(prefers-color-scheme: light)" srcset=".github/assets/metrics-light.svg" />
    <img alt="WhyHidden measured surface telemetry" src=".github/assets/metrics-light.svg" width="100%" />
  </picture>
</p>

Counts come directly from [`WhyHidden.lua`](WhyHidden.lua) and [`test/harness/run.js`](test/harness/run.js). Probe storage keeps at most `100` snapshots in `WhyHiddenDB` (oldest entries rotate out when full).

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/divider-dark.svg" />
  <source media="(prefers-color-scheme: light)" srcset=".github/assets/divider-light.svg" />
  <img alt="" src=".github/assets/divider-light.svg" width="100%" />
</picture>

## Reference

<details><summary><strong>Checked predicates and read-only probe APIs</strong></summary>

`C_Secrets` predicates queried by WhyHidden (19 total):

- Global: `HasSecretRestrictions`, `ShouldAurasBeSecret`, `ShouldCooldownsBeSecret`
- Unit checks: `ShouldUnitIdentityBeSecret` (`name`), `ShouldUnitHealthMaxBeSecret` (`max health`), `ShouldUnitPowerBeSecret` (`power`), `ShouldUnitPowerMaxBeSecret` (`power max`), `ShouldUnitStatsBeSecret` (`stats`), `ShouldUnitSpellCastingBeSecret` (`casting`)
- Conditional unit checks: `ShouldUnitSpellCastBeSecret` (`current cast`, from `UnitCastingInfo` / `UnitChannelInfo`), `ShouldUnitComparisonBeSecret` (`unit compare`, non-player units), `CanCompareUnitTokens` (probe matrix, non-player units), `ShouldUnitThreatValuesBeSecret` (`threat`, when `UnitCanAttack("player", unit)` is true), `ShouldUnitThreatStateBeSecret` (`threat state`, when `UnitCanAttack("player", unit)` is true)
- Per-spell checks (`/whh spell`): `ShouldSpellAuraBeSecret`, `ShouldSpellCooldownBeSecret`, `GetSpellAuraSecrecy`, `GetSpellCastSecrecy`, `GetSpellCooldownSecrecy`

Read-only `SecretReturns` APIs sampled by `/whh probe` (19 total):

- `UnitHealth`, `UnitHealthMissing`, `UnitHealthPercent`, `UnitGetIncomingHeals`, `UnitGetTotalAbsorbs`, `UnitGetTotalHealAbsorbs`
- `UnitInRange`, `UnitCastingDuration`, `UnitPowerBarTimerInfo`, `UnitSpellTargetName`, `UnitSpellTargetClass`
- `GetRaidTargetIndex`, `PlayerIsSpellTarget`, `UnitPercentHealthFromGUID`
- `ClosestUnitPosition`, `ClosestGameObjectPosition`
- `C_CombatText.GetCurrentEventInfo`, `C_PvP.GetArenaOpponentSpec`, `C_SpellDiminish.ShouldTrackSpellDiminishCategory`

Each probed API is classified as `secret`, `plain`, `empty`, `unavailable`, or `error`. Mutating APIs are never called.

</details>

<details><summary><strong>Caveats and edge cases</strong></summary>

- The health check covers **maximum health**, not current health.
- The general casting, aura, and cooldown predicates describe categories, not every spell's exceptions; use `/whh spell <id>` to inspect a single spell.
- "Nothing hidden in checked values" is not a guarantee that every client value is public.
- Build support for secret values does not mean every restriction is currently active.
- Instance labels describe location, not proof of an active encounter.
- Secret or unreadable names fall back to unit tokens such as `target`.
- Secret cast metadata is left uninspected and counted as `unknown`.
- Tooltips show a partial query's unknown count (`(+N unknown)`) when at least one category is known to be hidden; otherwise they stay silent.
- `/whh` distinguishes an unavailable `C_Secrets` API from a confirmed `HasSecretRestrictions = false` result.

</details>

<details><summary><strong>Client compatibility and tooltip hooks</strong></summary>

Targets the WoW Forever beta (interface `16001`) and Midnight retail clients (`12.1.0` / `120100`, `12.1.5` / `120105`, and `12.1.7` / `120107`).

- Modern clients use `TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, ...)`.
- Older clients fall back to `OnTooltipSetUnit` only if `GameTooltip:HasScript("OnTooltipSetUnit")` is supported. Only one path is registered so clients exposing both APIs do not get duplicate annotations.
- If neither hook exists, `/whh` still works.
- Clients without `C_Secrets` get no login banner or tooltip annotations.
- Compatibility is covered by simulated API tests; in-game verification on the current client builds is still required.

</details>

<details><summary><strong>Development and testing</strong></summary>

Run `npm ci` followed by `npm test` to execute `WhyHidden.lua` under a Lua VM (`fengari`) against a stubbed WoW client (login, tooltip gating, signature drift, channels, color integrity, and probe JSON round-trip). No game install is needed.

The suite runs across 7 tooltip hook modes (`modern`, `legacy`, `both`, `unsupported`, `no-hasscript`, `no-enum`, `no-postcall`), including clients that reject `OnTooltipSetUnit`. Strict cast and stats signatures, unreadable names and casts, invalid predicate results, help, instance context, and event cleanup have regression coverage. Secret-value sentinels test the guards, but do not emulate WoW's taint engine.

CI (`.github/workflows/ci.yml`) runs the test suite on Ubuntu and Windows (Node 20 and 22) plus [`wow-secret-lint`](https://github.com/Booyaka101/wow-secret-lint).

</details>

## Why this exists

From the author of [wow-secret-lint](https://github.com/Booyaka101/wow-secret-lint), the linter addon developers use to find secret-value breakage before it ships. That tool tells developers which calls can go dark. This one tells players what is dark right now. Same system, other side of the counter.

## Support

If WhyHidden helps you sort out secret-value behavior, you can support maintenance via [GitHub Sponsors](https://github.com/sponsors/Booyaka101).

## License

[MIT](LICENSE)
