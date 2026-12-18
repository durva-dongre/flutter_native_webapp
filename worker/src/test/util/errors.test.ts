import { readJson } from '../support/json';
import { describe, it, expect } from 'vitest';
import { ok, fail, failFromAppError } from '../../util/errors';
import { AppError, invalidInput } from '../../env';

// stripUndefined isn't exported directly; test it through ok()'s data stripping,
// plus exercise the array/object-nesting nuances via crafted inputs passed to ok().

describe('ok()', () => {
  it('wraps data with ok:true, 200 status, correct content-type', async () => {
    const res = ok({ x: 1 });
    expect(res.status).toBe(200);
    expect(res.headers.get('content-type')).toBe('application/json; charset=utf-8');
    const body = await readJson(res);
    expect(body).toEqual({ ok: true, data: { x: 1 } });
  });

  it('strips top-level undefined values from data', async () => {
    const res = ok({ x: 1, y: undefined });
    const body = await readJson(res);
    expect(body.data).toEqual({ x: 1 });
    expect(body.data).not.toHaveProperty('y');
  });

  it('strips nested undefined values', async () => {
    const res = ok({ a: { b: undefined, c: 1 } });
    const body = await readJson(res);
    expect(body.data).toEqual({ a: { c: 1 } });
  });

  it('preserves null, distinct from undefined', async () => {
    const res = ok({ a: null });
    const body = await readJson(res);
    expect(body.data).toEqual({ a: null });
  });

  it('pins current array behavior: a top-level undefined array element is not deleted', async () => {
    // Note: arrays and objects are NOT treated symmetrically by stripUndefined.
    // An undefined array element survives the map (as undefined), and only
    // collapses to null once JSON.stringify serializes the response body.
    const res = ok({ list: [1, undefined, 3] });
    const text = await res.text();
    const parsed = JSON.parse(text);
    // After JSON round-trip, undefined array elements become null.
    expect(parsed.data.list).toEqual([1, null, 3]);
  });

  it('strips undefined from an object nested inside an array', async () => {
    const res = ok({ list: [{ a: undefined, b: 1 }] });
    const body = await readJson(res);
    expect(body.data.list).toEqual([{ b: 1 }]);
  });

  it('honors a custom httpStatus', async () => {
    const res = ok({ x: 1 }, { httpStatus: 201 });
    expect(res.status).toBe(201);
  });
});

describe('fail()', () => {
  it('omits sub_code entirely when not provided', async () => {
    const res = fail('INVALID_INPUT', 'bad field', 400);
    const body = await readJson(res);
    expect(body).toEqual({ ok: false, error: { code: 'INVALID_INPUT', message: 'bad field' } });
    expect(body.error).not.toHaveProperty('sub_code');
  });

  it('includes sub_code when provided', async () => {
    const res = fail('CONFLICT', 'cap reached', 409, 'weekly_cap');
    const body = await readJson(res);
    expect(body).toEqual({ ok: false, error: { code: 'CONFLICT', message: 'cap reached', sub_code: 'weekly_cap' } });
  });
});

describe('failFromAppError', () => {
  it('forwards code/message/httpStatus/subCode exactly', async () => {
    const err = new AppError('UNAUTHORIZED', 'nope', 401, 'bad_token');
    const res = failFromAppError(err);
    expect(res.status).toBe(401);
    const body = await readJson(res);
    expect(body).toEqual({ ok: false, error: { code: 'UNAUTHORIZED', message: 'nope', sub_code: 'bad_token' } });
  });

  it('omits sub_code when the AppError has none', async () => {
    const res = failFromAppError(invalidInput('x'));
    const body = await readJson(res);
    expect(body.error).not.toHaveProperty('sub_code');
  });
});
