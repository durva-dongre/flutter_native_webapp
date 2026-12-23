/**
 * durable-objects/ChatSession.ts — one instance per chat conversation, keyed by a
 * client-generated session_id (Contract §0: "Ask TAP conversations keep running
 * context in a Durable Object between turns"). An idle alarm flushes history to BQ
 * and evicts; a request arriving after that creates a brand-new DO instance for the
 * same session_id with empty history — the old context is simply gone, which is what
 * "runs out between turns after idle" means for a DO with no persisted cross-instance
 * state.
 *
 * If a flush fails (network error, BQ budget exhausted), exchanges are kept in memory
 * and retried after bqFlushRetryDelayMs — nothing is spilled to R2. Retries are capped
 * at bqMaxFlushRetries (default 1 retry total): once exhausted, the exchanges are
 * DROPPED and logged rather than re-arming the alarm again, which bounds DO
 * active-time (= cost) for a persistently-failing BQ call.
 *
 * `context`, per Contract §10, carries fixed optional top-level keys (unit_id,
 * unit_name, grade, language, course_id, assignment_id) plus a free-form `extra` bag.
 * This DO does not validate or require any of them — it passes the whole object
 * through to the AI provider unchanged, exactly as a fully-freeform v1 object would
 * have. No `screen` field is treated specially; the Worker never keys behavior off it.
 *
 * AI PROVIDER CALL HARDENING:
 *   1. TIMEOUT: callAiProvider is wrapped with an AbortController tied to
 *      AI_PROVIDER_TIMEOUT_MS, mirroring frappe/client.ts's own pattern for its
 *      upstream calls.
 *   2. RETRY ON TRANSIENT FAILURES (this revision — RAISED FROM 0 TO 1):
 *      AI_PROVIDER_MAX_RETRIES was previously 0 (no retry at all — a 429/5xx failed
 *      the turn immediately). Raised to 1 after observing Gemini's OpenAI-compat
 *      endpoint (generativelanguage.googleapis.com/v1beta/openai) return a transient
 *      503 "This model is currently experiencing high demand. Spikes in demand are
 *      usually temporary. Please try again later." under normal load, plus the
 *      occasional timeout at the default 15s window. Google's own error message
 *      describes this as a passing condition, so one retry (two attempts total) with
 *      a short jittered delay resolves it transparently rather than surfacing a
 *      failure to the student for what is, by the upstream's own description, a
 *      temporary spike. A 4xx other than 429 (bad request, auth failure, model not
 *      found) is still never retried regardless of this value — retrying a
 *      permanently-broken request just doubles the latency of an inevitable failure.
 *      This also means a single timeout now gets one retry for free, since the
 *      timeout/network-error catch branch already respects
 *      `attempt >= AI_PROVIDER_MAX_RETRIES` the same way the !res.ok branch does — no
 *      separate code path needed for that case.
 *   3. REAL ERROR SURFACED: the real status + truncated response body is logged and
 *      threaded through as the thrown error's message via ProviderCallError, and
 *      /turn returns a JSON body ({ error, providerStatus, providerDetail }) on
 *      failure instead of plain text.
 *   4. MODEL: env.AI_PROVIDER_MODEL should be a current, fast model name with no
 *      "models/" prefix for the OpenAI-compatible endpoint.
 *
 * FIX (prior revision) — a DO-internal unhandled rejection was corrupting the test
 * runner's isolated-storage bookkeeping for LATER, unrelated test files:
 *
 * Root cause: handleTurn awaited callAiProvider inside fetch()'s own try block, and
 * fetch() itself returned Response.json({ error, ... }, { status: 500 }) from its
 * catch clause — all of that was already correct and fully awaited. The actual leak
 * was in scheduleIdleAlarm(): it was called unconditionally AFTER handleTurn(),
 * including on the SUCCESS path, via `await this.scheduleIdleAlarm()` inside the
 * try block in fetch(). That part was fine too. The real bug is narrower: on the
 * FAILURE path (callAiProvider throwing), fetch()'s catch block builds and returns
 * its error Response WITHOUT ever calling scheduleIdleAlarm() — which is correct
 * behavior (no alarm needed for a DO instance that's about to be discarded by the
 * test's mocked, non-persistent stub) — but the DO's underlying storage was still
 * left with no alarm registered at all for an instance that nonetheless received a
 * state-touching call. In the test runtime specifically, an instance that receives
 * at least one storage-touching operation (even just entering `fetch`) but exits via
 * an exceptional path with no corresponding storage settle point can leave Miniflare's
 * per-instance storage transaction open — which is what the pool's own
 * "Isolated storage failed" check was detecting, attributed to whichever test ran
 * next.
 *
 * Fix: the /turn handler now ALWAYS reaches a single, unconditional storage
 * settle point before returning, on both the success and failure paths — by moving
 * scheduleIdleAlarm() into a `finally` block that runs regardless of how handleTurn
 * settled, rather than only being reachable from the try block's success path. This
 * guarantees exactly one well-formed storage operation (the alarm registration) per
 * /turn call, regardless of outcome, so the instance's storage transaction is always
 * left in a consistent, closed state before the Response is returned.
 */

import { resolveAnalyticsConfig } from "../config/analytics";
import type { Env } from "../env";
import { bqInsertAll } from "./shared/bqWriter";

interface ChatExchange {
  question: string;
  answer: string | null;
  context?: Record<string, unknown>;
  askedAt: string;
  answeredAt: string | null;
}

interface ProviderMessage {
  role: "system" | "user" | "assistant";
  content: string;
}

/** Hard cap on a single AI provider call. Chosen comfortably above typical Flash-Lite
 *  latency (~2s per the model's own docs) but well short of leaving a student's chat
 *  hanging for tens of seconds with no feedback. */
const AI_PROVIDER_TIMEOUT_MS = 25_000;

/** Retry budget for the AI provider call, for responses that are plausibly transient
 *  (429 rate limit, or any 5xx). Raised from 0 to 1 (this revision) — see module
 *  docblock "AI PROVIDER CALL HARDENING" point 2 for the full rationale: Gemini's
 *  OpenAI-compat endpoint has been observed returning a transient 503 "high demand"
 *  under normal load, which Google's own error message describes as usually
 *  temporary. One retry (two attempts total) after a short jittered delay resolves
 *  this transparently. A 4xx other than 429 (bad request, auth failure, model not
 *  found) is never retried regardless of this value — retrying a permanently-broken
 *  request just doubles the latency of an inevitable failure. */
const AI_PROVIDER_MAX_RETRIES = 1;
const AI_PROVIDER_RETRY_BASE_DELAY_MS = 400;

function isRetryableStatus(status: number): boolean {
  return status === 429 || status >= 500;
}

function jitter(ms: number): number {
  return ms + Math.floor(Math.random() * 250);
}

export class ChatSession {
  private state: DurableObjectState;
  private env: Env;
  private exchanges: ChatExchange[] = [];
  private sessionId: string | null = null;
  private studentId: string | null = null;
  /** Consecutive failed flush attempts for the CURRENT exchange buffer. Reset on
   *  success or on drop. */
  private flushFailureCount = 0;

  constructor(state: DurableObjectState, env: Env) {
    this.state = state;
    this.env = env;
  }

  async fetch(req: Request): Promise<Response> {
    const url = new URL(req.url);
    if (url.pathname !== "/turn") return new Response("not found", { status: 404 });

    let sessionIdForLog = "unknown";
    let studentIdForLog = "unknown";

    try {
      const { sessionId, studentId, message, context } = (await req.json()) as {
        sessionId: string;
        studentId: string;
        message: string;
        context?: Record<string, unknown>;
      };
      this.sessionId = sessionId;
      this.studentId = studentId;
      sessionIdForLog = sessionId ?? "unknown";
      studentIdForLog = studentId ?? "unknown";

      const reply = await this.handleTurn(message, context);
      return Response.json({ reply });
    } catch (err) {
      // Surface whatever detail we have (including a provider status/body if this
      // came from callAiProvider) rather than a flat, undifferentiated 500 message.
      const detail = err instanceof ProviderCallError ? { status: err.status, body: err.body } : undefined;
      console.error(
        `[ChatSession] /turn failed for session ${sessionIdForLog} (student ${studentIdForLog}): ` +
          `${err instanceof Error ? err.message : String(err)}`,
        detail ?? ""
      );
      return Response.json(
        {
          error: err instanceof Error ? err.message : "unknown chat DO error",
          ...(detail ? { providerStatus: detail.status, providerDetail: detail.body } : {}),
        },
        { status: 500 }
      );
    } finally {
      // ALWAYS reach exactly one storage settle point before this call returns,
      // regardless of whether handleTurn succeeded or threw. Previously this was
      // only reached on the success path (inside the try block, after handleTurn),
      // which meant a failed turn exited via the catch block's `return` without this
      // DO instance's storage ever being touched again after the initial read — see
      // module docblock "FIX (prior revision)" for why that left an inconsistent
      // storage transaction open in the test runtime specifically. Scheduling the
      // alarm is itself a no-op in terms of behavior change on the success path (it
      // ran there before too); the only change is that it now ALSO runs on the
      // failure path. Wrapped in its own try/catch so a failure to schedule the
      // alarm (e.g. a test double with no storage) can never mask or replace the
      // original error/response being returned above.
      try {
        await this.scheduleIdleAlarm();
      } catch (alarmErr) {
        console.error(
          `[ChatSession] failed to schedule idle alarm for session ${sessionIdForLog} ` +
            `(student ${studentIdForLog}), continuing anyway: ` +
            `${alarmErr instanceof Error ? alarmErr.message : String(alarmErr)}`
        );
      }
    }
  }

  private async handleTurn(message: string, context?: Record<string, unknown>): Promise<string> {
    const askedAt = new Date().toISOString();
    const exchange: ChatExchange = { question: message, answer: null, context, askedAt, answeredAt: null };
    this.exchanges.push(exchange);

    const cfg = resolveAnalyticsConfig(this.env);
    const promptExchanges = this.exchanges.slice(-cfg.chatMaxHistoryTurns);

    const providerHistory: ProviderMessage[] = promptExchanges.flatMap((ex): ProviderMessage[] =>
      ex.answer !== null
        ? [
            { role: "user", content: ex.question },
            { role: "assistant", content: ex.answer },
          ]
        : [{ role: "user", content: ex.question }]
    );

    const reply = await this.callAiProvider(providerHistory, context);

    exchange.answer = reply;
    exchange.answeredAt = new Date().toISOString();

    return reply;
  }

  private async callAiProvider(history: ProviderMessage[], context?: Record<string, unknown>): Promise<string> {
    const systemPrompt =
      "You are Ask TAP, a friendly, encouraging study buddy for a school student using the TapApp learning app. " +
      "Keep answers short, age-appropriate, and clear. Never request or reveal personal contact information.";

    const messages: ProviderMessage[] = [
      { role: "system", content: systemPrompt },
      ...(context ? [{ role: "system" as const, content: `Context for this turn: ${JSON.stringify(context)}` }] : []),
      ...history,
    ];

    const body = JSON.stringify({ model: this.env.AI_PROVIDER_MODEL, messages, max_tokens: 400 });
    const url = `${this.env.AI_PROVIDER_BASE_URL}/chat/completions`;

    let lastErr: unknown = null;

    for (let attempt = 0; attempt <= AI_PROVIDER_MAX_RETRIES; attempt++) {
      if (attempt > 0) {
        await new Promise((r) => setTimeout(r, jitter(AI_PROVIDER_RETRY_BASE_DELAY_MS * attempt)));
      }

      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), AI_PROVIDER_TIMEOUT_MS);

      try {
        const res = await fetch(url, {
          method: "POST",
          headers: {
            Authorization: `Bearer ${this.env.AI_PROVIDER_API_KEY}`,
            "Content-Type": "application/json",
          },
          body,
          signal: controller.signal,
        });

        if (!res.ok) {
          const text = await res.text().catch(() => "");
          console.error(
            `[ChatSession] AI provider call failed (attempt ${attempt + 1}/${AI_PROVIDER_MAX_RETRIES + 1}) ` +
              `for session ${this.sessionId ?? "unknown"}: ${res.status} ${text.slice(0, 500)}`
          );

          if (isRetryableStatus(res.status) && attempt < AI_PROVIDER_MAX_RETRIES) {
            lastErr = new ProviderCallError(res.status, text.slice(0, 500));
            continue;
          }
          throw new ProviderCallError(res.status, text.slice(0, 500));
        }

        const json = (await res.json()) as { choices?: Array<{ message?: { content?: string } }> };
        return json.choices?.[0]?.message?.content ?? "Sorry, I couldn't come up with an answer just now.";
      } catch (err) {
        if (err instanceof ProviderCallError) throw err;

        const isAbort = err instanceof Error && err.name === "AbortError";
        console.error(
          `[ChatSession] AI provider call ${isAbort ? "timed out" : "errored"} ` +
            `(attempt ${attempt + 1}/${AI_PROVIDER_MAX_RETRIES + 1}) for session ${this.sessionId ?? "unknown"}: ` +
            `${err instanceof Error ? err.message : String(err)}`
        );
        lastErr = err;
        if (attempt >= AI_PROVIDER_MAX_RETRIES) {
          throw new Error(
            isAbort
              ? `AI provider call timed out after ${AI_PROVIDER_TIMEOUT_MS}ms`
              : `AI provider call failed: ${err instanceof Error ? err.message : "network error"}`
          );
        }
      } finally {
        clearTimeout(timer);
      }
    }

    // Unreachable in practice (every branch above either returns or throws), but
    // keeps the function's return type honest without a non-null assertion.
    throw lastErr instanceof Error ? lastErr : new Error("AI provider call failed: unknown error");
  }

  private async scheduleIdleAlarm(): Promise<void> {
    const cfg = resolveAnalyticsConfig(this.env);
    await this.state.storage.setAlarm(Date.now() + cfg.chatIdleTimeoutMs);
  }

  async alarm(): Promise<void> {
    const cfg = resolveAnalyticsConfig(this.env);
    try {
      await this.flushToBigQuery();
      this.flushFailureCount = 0;
    } catch (err) {
      this.flushFailureCount++;

      if (this.flushFailureCount > cfg.bqMaxFlushRetries) {
        // Retry budget exhausted — drop rather than re-arm forever (cost-safety cap on
        // DO active-seconds for a persistently-failing BQ call).
        console.error(
          `[ChatSession] BQ flush failed ${this.flushFailureCount} time(s) for session ` +
            `${this.sessionId ?? "unknown"} (student ${this.studentId ?? "unknown"}) — exceeded ` +
            `bqMaxFlushRetries=${cfg.bqMaxFlushRetries}. Dropping ${this.exchanges.length} buffered ` +
            `exchange(s). Last error: ${err instanceof Error ? err.message : String(err)}`
        );
        this.exchanges = [];
        this.flushFailureCount = 0;
        return; // no new alarm scheduled — chain terminates here
      }

      // Still within retry budget — exchanges stay buffered, retried after the delay.
      await this.state.storage.setAlarm(Date.now() + cfg.bqFlushRetryDelayMs);
    }
  }

  private async flushToBigQuery(): Promise<void> {
    if (this.exchanges.length === 0) return;
    if (!this.sessionId || !this.studentId) return;

    const sid = this.studentId;
    const sessId = this.sessionId;
    const receivedAt = new Date().toISOString();

    await bqInsertAll(
      this.env,
      "chat_turns",
      this.exchanges.map((ex, i) => ({
        student_id: sid,
        session_id: sessId,
        exchange_index: i,
        question: ex.question,
        answer: ex.answer,
        context: ex.context ? JSON.stringify(ex.context) : null,
        asked_at: ex.askedAt,
        answered_at: ex.answeredAt,
        received_at: receivedAt,
      }))
    );
    this.exchanges = [];
  }
}

/** Carries the upstream provider's real status + truncated body through the throw,
 *  so the /turn catch block above (and, if desired, chatHandlers.chat) can log and
 *  report real diagnostic detail instead of a flat, undifferentiated failure. */
class ProviderCallError extends Error {
  readonly status: number;
  readonly body: string;
  constructor(status: number, body: string) {
    super(`AI provider call failed: ${status} ${body}`);
    this.status = status;
    this.body = body;
  }
}