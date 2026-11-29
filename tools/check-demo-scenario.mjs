#!/usr/bin/env node
// Plays design/fixtures/demo/scenario.json the way the native demo players do
// (design/fixtures/demo/README.md "Player rules") and dispatches every event
// into the real Rust core through the built wasm package.
//
// Two passes over the script, so every turn runs twice and both approval
// branches run:
//   pass A: press each suggestion (exact prompt) and approve the approval.
//   pass B: send free text (next turn in order, wrapping) and reject it.
// Then every approval turn runs once more and is stopped while the approval is
// pending: it expires, the streaming message is cancelled, then the run.
// Delays are summed as simulated time, not slept, so the check is fast.
//
// Fails on: a structurally invalid script, any rejected event, a sequence
// error (buffered or duplicate), a duplicate id, a turn over 15 s of simulated
// time, a finished run that does not end with run.completed, a stopped run that
// leaves anything pending, a dangling citation link, an approval with an
// `expiresAt` (the prompt would show the raw timestamp), an assistant attachment
// added after its message's text (it would jump above the reply), or a required
// element kind that never appears in the core's snapshots.

import { execFileSync } from 'node:child_process';
import { existsSync, readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..');
const SCENARIO_PATH = join(ROOT, 'design/fixtures/demo/scenario.json');
const PKG = join(ROOT, 'bindings/wasm/js');
const WASM_PATH = join(PKG, 'wasm/aiux_wasm_bg.wasm');
const SESSION_ID = 'demo';
const MAX_TURN_MS = 15000;
const FREE_TEXT = 'Can you go again?';

const STEP_TYPES = new Set([
  'message.created',
  'message.updated',
  'part.added',
  'part.updated',
  'tool.started',
  'tool.progress',
  'tool.completed',
  'tool.failed',
  'approval.requested',
  'run.completed',
]);
const INTRO_TYPES = new Set([
  'message.created',
  'message.updated',
  'part.added',
  'part.updated',
]);

// Element kinds that must appear in the core's snapshots during the play.
const REQUIRED_KINDS = [
  'status',
  'reasoning',
  'reasoning:done',
  'markdown',
  'text',
  'citation',
  'steps:chainOfThought',
  'steps:plan',
  'steps:task',
  'steps:queue',
  'steps:subagent',
  'fileTree',
  'terminal',
  'terminal:output',
  'test:passed',
  'test:failed',
  'test:skipped',
  'test:running',
  'stackTrace',
  'checkpoint',
  'suggestions',
  'attachment',
  'tool',
  'tool:running',
  'tool:completed',
  'tool:failed',
  'approval:requested',
  'approval:approved',
  'approval:rejected',
  'approval:expired',
  'run:usage',
];

const failures = [];
const fail = (message) => failures.push(message);

class Abort extends Error {}

function validateScenario(raw, scenario) {
  if (typeof scenario.title !== 'string' || !scenario.title) fail('title must be a non-empty string');
  if (!Array.isArray(scenario.intro) || scenario.intro.length === 0) fail('intro must be a non-empty step list');
  if (!Array.isArray(scenario.turns) || scenario.turns.length === 0) fail('turns must be a non-empty list');

  for (const match of raw.matchAll(/\{([A-Za-z_]+)\}/g)) {
    if (match[1] !== 'n' && match[1] !== 'prompt') fail(`unknown placeholder {${match[1]}}`);
  }

  validateSteps(scenario.intro, 'intro', INTRO_TYPES);

  const introSuggestions = scenario.intro.find((s) => s.payload?.part?.type === 'suggestions');
  const introPrompts = (introSuggestions?.payload.part.items ?? []).map((i) => i.prompt);
  const turnPrompts = (scenario.turns ?? []).map((t) => t.prompt);
  if (JSON.stringify(introPrompts) !== JSON.stringify(turnPrompts)) {
    fail('intro suggestions must list exactly the turn prompts, in turn order');
  }

  const ids = new Set();
  const prompts = new Set();
  (scenario.turns ?? []).forEach((turn, index) => {
    const where = `turns[${index}] (${turn.id})`;
    if (!turn.id || ids.has(turn.id)) fail(`${where}: id missing or duplicate`);
    ids.add(turn.id);
    if (!turn.label) fail(`${where}: label missing`);
    if (!turn.prompt || prompts.has(turn.prompt)) fail(`${where}: prompt missing or duplicate`);
    prompts.add(turn.prompt);
    if (!Array.isArray(turn.steps) || turn.steps.length === 0) fail(`${where}: steps missing`);

    const approvalSteps = (turn.steps ?? []).filter((s) => s.type === 'approval.requested');
    const paths = [];
    if (approvalSteps.length > 0) {
      if (approvalSteps.length !== 1 || turn.steps.at(-1).type !== 'approval.requested') {
        fail(`${where}: approval.requested must be the only, last step`);
      }
      if (!Array.isArray(turn.onApprove) || !Array.isArray(turn.onReject)) {
        fail(`${where}: approval turns need onApprove and onReject`);
      }
      paths.push(['onApprove', turn.onApprove], ['onReject', turn.onReject]);
    } else {
      if (turn.onApprove || turn.onReject) fail(`${where}: onApprove/onReject without approval.requested`);
      paths.push(['steps', turn.steps]);
    }

    for (const [name, steps] of paths) {
      if (!Array.isArray(steps)) continue;
      const path = `${where}.${name}`;
      validateSteps(steps, path, STEP_TYPES);
      const last = steps.at(-1);
      if (last?.type !== 'run.completed' || last.payload?.runId !== 'run-{n}') {
        fail(`${path}: the last step must be run.completed for run-{n}`);
      }
      if (steps.slice(0, -1).some((s) => s.type === 'run.completed')) {
        fail(`${path}: run.completed may only be the last step`);
      }
    }
  });
}

function validateSteps(steps, where, allowed) {
  const withText = new Set();
  steps.forEach((step, i) => {
    const at = `${where}[${i}]`;
    if (!Number.isInteger(step.delayMs) || step.delayMs < 0) fail(`${at}: delayMs must be an integer >= 0`);
    const part = step.payload?.part;
    if (step.stream) withText.add(step.stream.messageId);
    if (part?.type === 'text' || part?.type === 'markdown') withText.add(step.payload.messageId);
    if (
      step.type === 'part.added' &&
      (part?.type === 'attachment' || part?.type === 'image') &&
      withText.has(step.payload.messageId)
    ) {
      fail(`${at}: add the attachment before the message's text`);
    }
    if (step.type === 'approval.requested' && step.payload?.approval?.expiresAt !== undefined) {
      fail(`${at}: approval must not set expiresAt`);
    }
    if (step.stream) {
      const s = step.stream;
      if (!s.messageId || !s.partId) fail(`${at}: stream needs messageId and partId`);
      if (typeof s.text !== 'string' || s.text.length === 0) fail(`${at}: stream text missing`);
      if (!Number.isInteger(s.chunkChars) || s.chunkChars < 1) fail(`${at}: chunkChars must be >= 1`);
      if (!Number.isInteger(s.everyMs) || s.everyMs < 0) fail(`${at}: everyMs must be >= 0`);
      return;
    }
    if (!allowed.has(step.type)) fail(`${at}: event type ${step.type} is not allowed here`);
    if (!step.payload || typeof step.payload !== 'object') fail(`${at}: payload missing`);
  });
}

function fill(value, n, prompt) {
  if (typeof value === 'string') {
    return value.split('{n}').join(String(n)).split('{prompt}').join(prompt);
  }
  if (Array.isArray(value)) return value.map((v) => fill(v, n, prompt));
  if (value && typeof value === 'object') {
    return Object.fromEntries(Object.entries(value).map(([k, v]) => [k, fill(v, n, prompt)]));
  }
  return value;
}

function chunks(text, size) {
  const chars = [...text];
  const out = [];
  for (let i = 0; i < chars.length; i += size) out.push(chars.slice(i, i + size).join(''));
  return out;
}

function kindsOf(snapshot, kinds) {
  for (const message of snapshot.messages ?? []) {
    for (const part of message.parts ?? []) {
      kinds.add(part.type);
      if (part.type === 'steps') kinds.add(`steps:${part.variant}`);
      if (part.type === 'reasoning' && part.state === 'done') kinds.add('reasoning:done');
      if (part.type === 'terminal' && part.output) kinds.add('terminal:output');
      if (part.type === 'testResults') {
        for (const suite of part.suites ?? []) {
          for (const test of suite.tests ?? []) kinds.add(`test:${test.status}`);
        }
      }
    }
  }
  for (const tool of snapshot.tools ?? []) kinds.add(`tool:${tool.status}`);
  for (const approval of snapshot.approvals ?? []) kinds.add(`approval:${approval.status}`);
  for (const run of snapshot.runs ?? []) if (run.usage) kinds.add('run:usage');
}

async function loadCore() {
  if (!existsSync(WASM_PATH)) {
    console.error('wasm build missing, running build:wasm');
    execFileSync(
      'npx',
      ['--yes', 'pnpm@10.27.0', '--filter', '@beyond-digital/aiux-core', 'build:wasm'],
      { cwd: ROOT, stdio: 'inherit' },
    );
  }
  const wasm = await import(pathToFileURL(join(PKG, 'wasm/aiux_wasm.js')).href);
  await wasm.default({ module_or_path: readFileSync(WASM_PATH) });
  const { AiuxSession, wasmCore } = await import(pathToFileURL(join(PKG, 'dist/index.js')).href);
  return { AiuxSession, core: wasmCore(wasm) };
}

async function main() {
  const raw = readFileSync(SCENARIO_PATH, 'utf8');
  const scenario = JSON.parse(raw);
  validateScenario(raw, scenario);
  if (failures.length) return;

  const { AiuxSession, core } = await loadCore();
  const session = AiuxSession.create(core, { protocolVersion: '0.2', sessionId: SESSION_ID });

  let sequence = 0;
  let clock = Date.parse('2026-11-29T09:00:00.000Z');
  let lastEvent = null;
  const eventIds = new Set();
  const entityIds = new Set();
  const kinds = new Set();
  const turnDurations = [];
  const runsSeen = [];
  let dispatched = 0;

  const emit = (type, payload) => {
    const envelope = {
      eventId: `evt-${sequence}`,
      sessionId: SESSION_ID,
      sequence,
      timestamp: new Date(clock).toISOString(),
      protocolVersion: '0.2',
      type,
      payload,
    };
    sequence += 1;
    if (eventIds.has(envelope.eventId)) throw new Abort(`duplicate eventId ${envelope.eventId}`);
    eventIds.add(envelope.eventId);

    // Entity ids that the core keys on must be created once per session.
    const key = (kind, id) => {
      if (!id) return;
      if (entityIds.has(`${kind}:${id}`)) throw new Abort(`duplicate ${kind} id "${id}" (${type})`);
      entityIds.add(`${kind}:${id}`);
    };
    if (type === 'message.created') key('message', payload.message.id);
    if (type === 'part.added') key(`part:${payload.messageId}`, payload.part.id);
    if (type === 'tool.started') key('tool', payload.tool.id);
    if (type === 'approval.requested') key('approval', payload.approval.id);
    if (type === 'run.completed') runsSeen.push(payload.runId);

    let report;
    try {
      report = session.dispatch(envelope);
    } catch (error) {
      throw new Abort(`${type} (sequence ${envelope.sequence}) rejected: ${error.message}`);
    }
    if (report.applied !== 1 || report.buffered !== 0 || report.duplicatesIgnored !== 0) {
      throw new Abort(`${type} (sequence ${envelope.sequence}) not applied cleanly: ${JSON.stringify(report)}`);
    }
    dispatched += 1;
    lastEvent = { type, runId: payload.runId };
    kindsOf(session.snapshot(), kinds);
  };

  // Plays one list of steps and returns the approval id it ends on, if any.
  const play = (steps, n, prompt) => {
    let approvalId = null;
    for (const step of steps.map((s) => fill(s, n, prompt))) {
      clock += step.delayMs;
      if (step.stream) {
        const s = step.stream;
        for (const delta of chunks(s.text, s.chunkChars)) {
          clock += s.everyMs;
          emit('text.delta', { messageId: s.messageId, partId: s.partId, delta });
        }
        continue;
      }
      emit(step.type, step.payload);
      if (step.type === 'approval.requested') approvalId = step.payload.approval.id;
    }
    return approvalId;
  };

  // Session creation, then the intro (no user message, no run).
  emit('session.created', {
    session: { id: SESSION_ID, title: scenario.title, createdAt: new Date(clock).toISOString() },
  });
  play(scenario.intro, 0, '');

  let lastIndex = -1;
  const pickTurn = (text) => {
    const exact = scenario.turns.findIndex((t) => t.prompt === text);
    const index = exact >= 0 ? exact : (lastIndex + 1) % scenario.turns.length;
    lastIndex = index;
    return index;
  };

  const passes = [
    { name: 'A (pressed suggestions, approve)', sends: scenario.turns.map((t) => t.prompt), decision: 'approved' },
    { name: 'B (free text, reject)', sends: scenario.turns.map(() => FREE_TEXT), decision: 'rejected' },
  ];

  let n = 0;
  const approvals = [];
  for (const pass of passes) {
    for (const text of pass.sends) {
      n += 1;
      const index = pickTurn(text);
      const turn = scenario.turns[index];
      const prompt = text;
      const started = clock;

      emit('message.created', { message: { id: `u-${n}`, role: 'user', status: 'complete' } });
      emit('part.added', { messageId: `u-${n}`, part: { id: `u-${n}-text`, type: 'text', text: prompt } });
      emit('run.started', { run: { id: `run-${n}`, status: 'running' } });

      const approvalId = play(turn.steps, n, prompt);
      if (approvalId) {
        const decision = pass.decision;
        clock += 1500; // the reader's decision time is not part of the live run
        emit('approval.resolved', {
          approvalId: fill(approvalId, n, prompt),
          resolution: { decision, resolvedAt: new Date(clock).toISOString(), resolvedBy: 'demo-reader' },
        });
        approvals.push({ id: approvalId, decision });
        play(decision === 'approved' ? turn.onApprove : turn.onReject, n, prompt);
      }

      if (lastEvent.type !== 'run.completed' || lastEvent.runId !== `run-${n}`) {
        fail(`turn ${n} (${turn.id}) did not end with run.completed for run-${n}`);
      }
      const duration = clock - started;
      turnDurations.push({ n, id: turn.id, mode: pass.name, ms: duration });
      if (duration > MAX_TURN_MS) fail(`turn ${n} (${turn.id}) takes ${duration} ms, over ${MAX_TURN_MS} ms`);
    }
  }

  // Stop at every pending approval, as the players do on cancel.
  const stopped = [];
  for (const turn of scenario.turns) {
    if (!turn.onApprove) continue;
    n += 1;
    emit('message.created', { message: { id: `u-${n}`, role: 'user', status: 'complete' } });
    emit('part.added', { messageId: `u-${n}`, part: { id: `u-${n}-text`, type: 'text', text: turn.prompt } });
    emit('run.started', { run: { id: `run-${n}`, status: 'running' } });
    const pending = play(turn.steps, n, turn.prompt);
    if (!pending) {
      fail(`turn ${turn.id}: no pending approval to stop at`);
      continue;
    }
    const approvalId = fill(pending, n, turn.prompt);
    emit('approval.resolved', {
      approvalId,
      resolution: { decision: 'expired', resolvedAt: new Date(clock).toISOString(), resolvedBy: 'demo-reader' },
    });
    for (const message of session.snapshot().messages ?? []) {
      if (message.status === 'streaming') {
        emit('message.updated', { messageId: message.id, status: 'cancelled' });
      }
    }
    emit('run.cancelled', { runId: `run-${n}`, reason: 'user pressed stop' });
    stopped.push({ runId: `run-${n}`, approvalId, messageId: `a-${n}` });
  }

  // Final state checks against the core.
  const snapshot = session.snapshot();
  const expectedRuns = passes.length * scenario.turns.length;
  for (let i = 1; i <= expectedRuns; i += 1) {
    const run = (snapshot.runs ?? []).find((r) => r.id === `run-${i}`);
    if (!run) fail(`run-${i} missing from snapshot`);
    else if (run.status !== 'completed') fail(`run-${i} status is ${run.status}, expected completed`);
  }
  for (const approval of approvals) {
    const live = (snapshot.approvals ?? []).find((a) => a.id === approval.id);
    if (!live) fail(`approval ${approval.id} missing from snapshot`);
    else if (live.status !== approval.decision) {
      fail(`approval ${approval.id} is ${live.status}, expected ${approval.decision}`);
    }
  }
  for (const { runId, approvalId, messageId } of stopped) {
    const run = (snapshot.runs ?? []).find((r) => r.id === runId);
    const approval = (snapshot.approvals ?? []).find((a) => a.id === approvalId);
    const message = (snapshot.messages ?? []).find((m) => m.id === messageId);
    if (run?.status !== 'cancelled') fail(`stopped ${runId} is ${run?.status}, expected cancelled`);
    if (approval?.status !== 'expired') fail(`stopped approval ${approvalId} is ${approval?.status}, expected expired`);
    if (message?.status !== 'cancelled') fail(`stopped message ${messageId} is ${message?.status}, expected cancelled`);
  }
  if (snapshot.activeRunId) fail(`run ${snapshot.activeRunId} is still active`);
  for (const message of snapshot.messages ?? []) {
    if (message.role !== 'assistant') continue;
    const cites = new Set((message.parts ?? []).filter((p) => p.type === 'citation').map((p) => p.citation?.id));
    for (const part of message.parts ?? []) {
      if (part.type !== 'markdown') continue;
      for (const match of (part.markdown ?? '').matchAll(/\]\(aiux-cite:([^)\s]+)\)/g)) {
        if (!cites.has(match[1])) fail(`message ${message.id}: aiux-cite:${match[1]} has no citation part`);
      }
    }
  }
  for (const kind of REQUIRED_KINDS) {
    if (!kinds.has(kind)) fail(`required element kind never appeared: ${kind}`);
  }

  session.dispose();

  console.log(`Played ${passes.length} passes over ${scenario.turns.length} turns: ${expectedRuns} runs, plus ${stopped.length} stopped at an approval; ${dispatched} events dispatched.`);
  for (const t of turnDurations) {
    console.log(`  run-${t.n} ${t.id.padEnd(16)} ${String(t.ms).padStart(6)} ms simulated  ${t.mode}`);
  }
  console.log(`Element kinds seen: ${[...kinds].sort().join(', ')}`);
}

try {
  await main();
} catch (error) {
  fail(error instanceof Abort ? error.message : `unexpected error: ${error.stack ?? error}`);
}

if (failures.length > 0) {
  console.error(`FAIL: ${failures.length} problem(s)`);
  for (const message of failures) console.error(`  - ${message}`);
  process.exit(1);
}
console.log('PASS: demo scenario plays cleanly through the core.');
process.exit(0);
