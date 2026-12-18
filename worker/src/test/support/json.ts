// worker/src/test/support/json.ts
export async function readJson<T = any>(res: Response): Promise<T> {
  return (await res.json()) as T;
}