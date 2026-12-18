import type { Env as WorkerEnv } from '../env';

declare module 'cloudflare:test' {
  interface ProvidedEnv extends WorkerEnv {}
}