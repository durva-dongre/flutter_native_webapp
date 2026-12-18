import { defineWorkersConfig } from '@cloudflare/vitest-pool-workers/config';

// worker/vitest.config.ts
//
// Wires vitest to run the test suite inside an actual Workers runtime
// (via @cloudflare/vitest-pool-workers / Miniflare) rather than plain
// Node — this is what makes `import { env, createExecutionContext,
// waitOnExecutionContext } from 'cloudflare:test'` resolve at all.
//
// wrangler.configPath points this at the SAME wrangler.toml used for
// `wrangler dev` / `wrangler deploy`, so bindings here never drift from
// the real deployed bindings (D1 "DB", Durable Objects StudentSession /
// ChatSession, the REQUEST_ANALYTICS Analytics Engine dataset, etc.).
//
// See src/test/setup.ts for the per-test D1 schema reset, and
// src/test/env.d.ts for the `cloudflare:test` ProvidedEnv augmentation
// that makes `env.DB` / `env.STUDENT_SESSION` / `env.CHAT_SESSION` type
// correctly from the real worker Env.
//
// FIX (this revision) — "Isolated storage failed" / "Failed to pop isolated
// storage stack frame" crashes surfacing on unrelated test files
// (config.test.ts, rateLimitUtil.test.ts) whenever they ran in the same test
// run as the Durable Object–touching suites (handlers-chat.test.ts,
// handlers-telemetry.test.ts):
//
// Root cause: with no isolation settings, @cloudflare/vitest-pool-workers
// runs every test file against ONE SHARED Miniflare worker instance for the
// whole run. StudentSession and ChatSession both schedule a Durable Object
// alarm on every call (state.storage.setAlarm, in scheduleAlarms /
// scheduleIdleAlarm) — this is real, independently-tracked storage activity
// that is NOT awaited by, and cannot be drained by, waitOnExecutionContext()
// on the caller's own ExecutionContext. When a test ends while that alarm
// registration is still the most recently touched storage on the shared
// instance, the pool's own per-test storage-stack-frame bookkeeping
// (onBeforeTryTask / onAfterTryTask / onAfterRunSuite) can find the stack in
// an inconsistent state — and because the instance is shared, the failure
// surfaces on whichever test or suite happens to be running at that moment,
// not necessarily the one that scheduled the alarm. This is exactly why the
// four affected files varied in which specific assertion failed, while the
// DO-touching tests themselves (handlers-chat, handlers-telemetry) kept
// passing their own assertions right up until the pool's teardown check.
//
// Fix: isolatedStorage: true (the default in current versions, set
// explicitly here so this is never silently lost on an upgrade) plus
// singleWorker: false, so each test FILE gets its own fresh worker instance
// and therefore its own, independent Durable Object storage. A DO alarm
// scheduled in handlers-chat.test.ts can then never be visible to, or
// interfere with, config.test.ts or rateLimitUtil.test.ts, because they are
// no longer sharing the same underlying instance at all. This does cost
// some wall-clock time (one Miniflare instance per file instead of one for
// the whole run), which is the correct trade for test correctness here.
//
// FIX (this revision, #2) — singleWorker: false alone was not sufficient:
// vitest can still launch multiple test files' worker instances CONCURRENTLY
// unless file-level parallelism is also turned off. Under concurrent isolate
// pressure, the same underlying DO-alarm/teardown race described above can
// still surface intermittently even with one worker instance per file,
// because the pool's per-file teardown bookkeeping is not fully immune to
// overlapping file runs in the installed @cloudflare/vitest-pool-workers
// version. fileParallelism: false serializes test FILES (tests within a file
// still run with vitest's normal concurrency), which is the same effect as
// always passing `--no-file-parallelism` on the CLI, and is what actually
// made the flaky "Isolated storage failed" failure on
// handlers-telemetry.test.ts go away in practice, on top of the
// singleWorker/isolatedStorage settings above.
export default defineWorkersConfig({
  test: {
    setupFiles: ['./src/test/setup.ts'],
    // Serialize test files (not just worker instances) — see "FIX (this
    // revision, #2)" above. Equivalent to always running with
    // `--no-file-parallelism`.
    fileParallelism: false,
    poolOptions: {
      workers: {
        wrangler: { configPath: './wrangler.toml' },
        // Run every test file in its own worker instance rather than sharing
        // one instance across the whole run. This is the actual fix for the
        // cross-file "Isolated storage failed" corruption described above —
        // without it, a Durable Object alarm scheduled by one file's tests
        // can still be pending storage activity when an unrelated file's
        // test tries to pop its own isolated-storage stack frame.
        singleWorker: false,
        isolatedStorage: true,
        miniflare: {
          // Analytics Engine has no local Miniflare simulator; handlers/tests
          // stub REQUEST_ANALYTICS.writeDataPoint directly via baseEnv()
          // (see src/test/support/fixtures.ts), so no binding override is
          // needed here — the real wrangler.toml binding is fine as-is for
          // local test runs (writeDataPoint() on it is a no-op outside
          // production).
          compatibilityDate: '2025-02-04',
          compatibilityFlags: ['nodejs_compat'],
        },
      },
    },
  },
});