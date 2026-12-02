import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import test from 'node:test';

const config = readFileSync(
  new URL('../../../hypr/hypridle/configuration.conf', import.meta.url),
  'utf8',
);
const wakeScript = new URL('../display-wake.sh', import.meta.url);
const hook = 'bash "$HOME/config/scripts/power/display-wake.sh"';
const dpmsOn = 'hl.dsp.dpms({ action = "on" })';
const dpmsOff = `hyprctl dispatch 'hl.dsp.dpms({ action = "off" })'`;

// Hyprland 0.56's hlDpms reads tableToggleAction: a positional string
// silently falls back to toggle, so an "on" command can switch the panel off.
test('hypridle runs the wake hook after sleep', () => {
  const command = config.match(/^\s*after_sleep_cmd\s*=\s*(.+)$/m)?.[1];
  assert.equal(command, `${hook} sleep`);
});

test('idle screen-off and activity use explicit opposite DPMS actions', () => {
  const listener = [...config.matchAll(/listener\s*\{([\s\S]*?)^\}/gm)]
    .map((match) => match[1])
    .find((body) => /timeout\s*=\s*700\b/.test(body));
  assert.ok(listener, 'screen-off listener must exist');
  assert.equal(listener.match(/on-timeout\s*=\s*(.+)/)?.[1], dpmsOff);
  assert.equal(listener.match(/on-resume\s*=\s*(.+)/)?.[1], `${hook} idle`);
});

test('no DPMS call uses the positional-string form that defaults to toggle', () => {
  assert.doesNotMatch(config + readFileSync(wakeScript, 'utf8'), /hl\.dsp\.dpms\(\s*["']/);
});

function runWake(t, reason, { wakes = true, refreshFails = false, offInitially = false } = {}) {
  const dir = mkdtempSync(join(tmpdir(), 'display-wake-'));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  const eventsPath = join(dir, 'events');
  for (const [name, body] of Object.entries({
    hyprctl: `
      if [ "$1" = dispatch ]; then
        printf '%s\\n' "$2" >> "$EVENTS"
        count=$(grep -Fc 'hl.dsp.dpms' "$EVENTS")
        if [ "$WAKES" = true ] && { [ "$OFF_INITIALLY" = false ] || [ "$count" -gt 1 ]; }; then
          touch "$EVENTS.awake"
        fi
        echo ok
      else
        on=false
        [ ! -f "$EVENTS.awake" ] || on=true
        printf '[{"disabled":false,"dpmsStatus":%s}]\\n' "$on"
      fi`,
    hyprdynamicmonitors: `
      printf 'refresh %s\\n' "$*" >> "$EVENTS"
      [ "$REFRESH_FAILS" = false ]`,
    logger: `printf '%s\\n' "$*" >> "$EVENTS"`,
    sleep: 'exit 0',
  })) {
    writeFileSync(join(dir, name), `#!/bin/sh\n${body}\n`, { mode: 0o755 });
  }
  const result = spawnSync('bash', [fileURLToPath(wakeScript), reason], {
    env: {
      ...process.env,
      PATH: `${dir}:${process.env.PATH}`,
      EVENTS: eventsPath,
      WAKES: String(wakes),
      REFRESH_FAILS: String(refreshFails),
      OFF_INITIALLY: String(offInitially),
    },
    encoding: 'utf8',
    timeout: 5000,
  });
  assert.ifError(result.error);
  return { status: result.status, events: readFileSync(eventsPath, 'utf8').trim().split('\n') };
}

test('sleep wake powers on before rechecking the monitor profile', (t) => {
  const { status, events } = runWake(t, 'sleep');
  assert.equal(status, 0);
  assert.deepEqual(events.filter((line) => /^(hl\.|refresh )/.test(line)), [dpmsOn, 'refresh run --run-once']);
  assert.match(events.at(-1), /confirmed an enabled output/);
});

test('idle activity retries an unconfirmed wake without changing the monitor profile', (t) => {
  const { status, events } = runWake(t, 'idle', { offInitially: true });
  assert.equal(status, 0);
  assert.deepEqual(events.filter((line) => /^(hl\.|refresh )/.test(line)), [dpmsOn, dpmsOn]);
});

test('an acknowledged dispatch is not counted as a wake if DPMS stays off', (t) => {
  const { status, events } = runWake(t, 'idle', { wakes: false });
  assert.equal(status, 1);
  assert.equal(events.filter((line) => line === dpmsOn).length, 4);
  assert.match(events.at(-1), /no enabled output has DPMS on after retries/);
});

test('a failed profile recheck is logged without preventing display wake', (t) => {
  const { status, events } = runWake(t, 'sleep', { refreshFails: true });
  assert.equal(status, 1);
  assert.ok(events.some((line) => line.includes('profile recheck failed')));
  assert.match(events.at(-1), /confirmed an enabled output/);
});
