/**
 * test/mocks.ts — the only place `globalThis.fetch` is intercepted. Every
 * handler test and every storage-layer test that talks to an external HTTP
 * API goes through this.
 */

import { vi } from 'vitest';

export interface FetchMockHandle {
  on(match: (req: Request) => boolean, respond: (req: Request) => Promise<Response> | Response): void;
  onFrappeMethod(
    methodDotted: string,
    impl: (body: any, attemptNumber: number) => { status: number; body?: unknown }
  ): void;
  callCountFor(methodDotted: string): number;
  reset(): void;
  restore(): void;
}

interface Handler {
  match: (req: Request) => boolean;
  respond: (req: Request) => Promise<Response> | Response;
}

export function installFetchMock(): FetchMockHandle {
  const handlers: Handler[] = [];
  const callCounts = new Map<string, number>();
  const originalFetch = globalThis.fetch;

  const mockedFetch = vi.fn(async (input: RequestInfo | URL, init?: RequestInit) => {
    const req = input instanceof Request ? (init ? new Request(input, init) : input) : new Request(input, init);
    const h = handlers.find((h) => h.match(req));
    if (!h) {
      throw new Error(`Unmocked fetch: ${req.method} ${req.url}`);
    }
    return h.respond(req);
  });

  globalThis.fetch = mockedFetch as unknown as typeof fetch;

  const handle: FetchMockHandle = {
    on(match, respond) {
      handlers.push({ match, respond });
    },
    onFrappeMethod(methodDotted, impl) {
      const pathSuffix = `/api/method/${methodDotted}`;
      handlers.push({
        match: (req) => req.method === 'POST' && req.url.endsWith(pathSuffix),
        respond: async (req) => {
          const count = (callCounts.get(methodDotted) ?? 0) + 1;
          callCounts.set(methodDotted, count);
          let body: any = {};
          try {
            body = await req.clone().json();
          } catch {
            body = {};
          }
          const { status, body: respBody } = impl(body, count);
          return new Response(JSON.stringify(respBody ?? {}), {
            status,
            headers: { 'content-type': 'application/json' },
          });
        },
      });
    },
    callCountFor(methodDotted) {
      return callCounts.get(methodDotted) ?? 0;
    },
    reset() {
      handlers.length = 0;
      callCounts.clear();
    },
    restore() {
      globalThis.fetch = originalFetch;
    },
  };

  return handle;
}

// ─────────────────────────────────────────────────────────────────────────
// Pre-built domain responders
// ─────────────────────────────────────────────────────────────────────────

export function mockGoogleOAuthToken(
  opts: { accessToken?: string; expiresIn?: number; status?: number } = {}
): (req: Request) => Response {
  return () => {
    if (opts.status && opts.status !== 200) {
      return new Response('oauth failure', { status: opts.status });
    }
    return Response.json({
      access_token: opts.accessToken ?? 'test-access-token',
      expires_in: opts.expiresIn ?? 3600,
      token_type: 'Bearer',
    });
  };
}

export function mockGcsMetadata(opts: {
  exists: boolean;
  sizeBytes?: number;
  contentType?: string;
  generation?: string;
  md5Hash?: string;
}): (req: Request) => Response {
  return () => {
    if (!opts.exists) {
      return new Response('not found', { status: 404 });
    }
    return Response.json({
      size: String(opts.sizeBytes ?? 12345),
      contentType: opts.contentType ?? 'image/webp',
      generation: opts.generation ?? '1670000000000000',
      md5Hash: opts.md5Hash ?? 'abc123==',
    });
  };
}

export function mockGcsPut(opts: { status?: number; failBody?: string } = {}): (req: Request) => Response {
  return () => {
    const status = opts.status ?? 200;
    if (status >= 300) {
      return new Response(opts.failBody ?? 'upload failed', { status });
    }
    return new Response('', { status });
  };
}

export function mockBqInsertAll(opts: { status?: number; insertErrors?: unknown[] } = {}): (req: Request) => Response {
  return () => {
    const status = opts.status ?? 200;
    if (status >= 300) {
      return new Response('bq failure', { status });
    }
    if (opts.insertErrors && opts.insertErrors.length > 0) {
      return Response.json({ insertErrors: opts.insertErrors });
    }
    return Response.json({});
  };
}

export function mockAiChatCompletion(opts: { content?: string; status?: number } = {}): (req: Request) => Response {
  return () => {
    const status = opts.status ?? 200;
    if (status >= 300) {
      return new Response('ai provider failure', { status });
    }
    return Response.json({
      choices: [{ message: { content: opts.content ?? 'Here is a helpful answer!' } }],
    });
  };
}
