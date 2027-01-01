// Executes the real WhyHidden.lua under fengari against the stubbed client in
// prelude.lua, then asserts behaviour through driver.lua. No WoW client needed.
//
//   npm ci && npm test
const fs = require('fs');
const path = require('path');
const fengari = require('fengari');
const { lua, lauxlib } = fengari;

const here = __dirname;
const read = (p) => fs.readFileSync(path.join(here, p), 'utf8');

const prelude = read('prelude.lua');
const addon = fs.readFileSync(path.join(here, '..', '..', 'WhyHidden.lua'), 'utf8');
const driver = read('driver.lua');
const regression = read('regression.lua');
const probe = read('probe.lua');

function readGlobalString(L, name) {
  lua.lua_getglobal(L, fengari.to_luastring(name));
  const val = lua.lua_tostring(L, -1);
  lua.lua_pop(L, 1);
  return val ? fengari.to_jsstring(val) : null;
}

// the addon must load as if from its own chunk: wrap it so its locals stay scoped
for (const mode of ['modern', 'legacy', 'both', 'unsupported', 'no-hasscript', 'no-enum', 'no-postcall']) {
  const program =
    `local TOOLTIP_MODE = "${mode}"\n` +
    prelude + '\ndo\n' + addon + '\nend\n' + driver + '\n' + regression + '\n' + probe;
  const L = lua.lua_newstate();
  fengari.lualib.luaL_openlibs(L);
  const status = lauxlib.luaL_dostring(L, fengari.to_luastring(program));
  if (status !== lua.LUA_OK) {
    const err = lua.lua_tostring(L, -1);
    console.log(`HARNESS FAILED (${mode}):`, err ? fengari.to_jsstring(err) : 'unknown');
    process.exit(1);
  }
  const exported = readGlobalString(L, 'PROBE_EXPORT_JSON');
  const emptyExported = readGlobalString(L, 'PROBE_EMPTY_EXPORT_JSON');
  lua.lua_close(L);

  const parsed = JSON.parse(exported);
  if (parsed.schemaVersion !== 1 || parsed.addon !== 'WhyHidden') {
    throw new Error(`Invalid probe export header (${mode})`);
  }
  if (!Array.isArray(parsed.snapshots) || parsed.snapshots.length !== 3) {
    throw new Error(`Expected 3 snapshots in probe export (${mode}), got ${parsed.snapshots && parsed.snapshots.length}`);
  }
  if (parsed.snapshots[0].apis.UnitHealth.status !== 'secret') {
    throw new Error(`Expected UnitHealth secret in snapshot 0 (${mode})`);
  }
  if (parsed.snapshots[1].apis.UnitHealth.status !== 'plain') {
    throw new Error(`Expected UnitHealth plain in snapshot 1 (${mode})`);
  }
  if (parsed.snapshots[0].context.instanceName !== 'Nagrand "Arena"') {
    throw new Error(`JSON string escaping round-trip failed (${mode})`);
  }
  if (parsed.snapshots[0].predicates.ShouldUnitThreatStateBeSecret !== true) {
    throw new Error(`Expected ShouldUnitThreatStateBeSecret true in snapshot 0 (${mode})`);
  }
  if (parsed.snapshots[0].predicates.ShouldUnitComparisonBeSecret !== true) {
    throw new Error(`Expected ShouldUnitComparisonBeSecret true in snapshot 0 (${mode})`);
  }
  if (parsed.snapshots[0].predicates.CanCompareUnitTokens !== false) {
    throw new Error(`Expected CanCompareUnitTokens false in snapshot 0 (${mode})`);
  }
  if (parsed.snapshots[1].predicates.ShouldUnitComparisonBeSecret !== undefined) {
    throw new Error(`Expected no ShouldUnitComparisonBeSecret for player snapshot (${mode})`);
  }

  const parsedEmpty = JSON.parse(emptyExported);
  if (!Array.isArray(parsedEmpty.snapshots) || parsedEmpty.snapshots.length !== 0) {
    throw new Error(`Empty probe export must serialize snapshots as [] (${mode})`);
  }
}
