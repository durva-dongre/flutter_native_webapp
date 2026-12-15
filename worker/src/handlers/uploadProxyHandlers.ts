/**
 * handlers/uploadProxyHandlers.ts
 * (Unchanged docblock content, plus:)
 *
 * OBJECT-KEY SHAPE CHANGE: parseObjectKey's return no longer carries a
 * studentId, so the old `parsed.studentId !== payload.studentId` defense-
 * in-depth check is removed — there is nothing left to compare. The real
 * guarantee (this PUT is authorized only for the exact (studentId,
 * objectKey) pair the upload token was minted for) is unchanged and still
 * enforced entirely by verifyUploadToken's HMAC check above.
 */

import type { Env } from "../env";
import { invalidInput, uploadSizeInvalid, unauthorized } from "../env";
import { config } from "../config/index";
import { verifyUploadToken } from "../storage/uploadToken";
import { parseObjectKey, findAcceptedFormatByExt } from "../storage/keys";
import { gcsSignUpload } from "../storage/gcs";
import type { RequestAnalyticsContext } from "../router";

async function uploadProxy(
  req: Request,
  env: Env,
  ctx: ExecutionContext,
  _setStudentId: (sid: string) => void,
  analytics: RequestAnalyticsContext
): Promise<Response> {
  const cfg = config(env, env as unknown as Record<string, string>, ctx);

  const url = new URL(req.url);
  const segments = url.pathname.split("/").filter(Boolean);
  const token = segments[segments.length - 1];

  const payload = await verifyUploadToken(token, env.MAGIC_LINK_SECRET);
  if (!payload) {
    throw unauthorized("upload token missing, malformed, or expired");
  }

  const parsed = parseObjectKey(payload.objectKey);
  const submissionType = parsed.submissionType;
  const matchedFormat = findAcceptedFormatByExt(submissionType, parsed.ext);
  if (!matchedFormat) {
    throw invalidInput("object_key's file extension is not an accepted upload format");
  }

  const maxSizeBytes = submissionType === "image" ? cfg.UPLOAD_MAX_BYTES_IMAGE : cfg.UPLOAD_MAX_BYTES_VIDEO;

  const contentLengthHeader = req.headers.get("content-length");
  const declaredBytes = contentLengthHeader !== null ? Number(contentLengthHeader) : null;
  if (declaredBytes !== null && Number.isFinite(declaredBytes) && declaredBytes > maxSizeBytes) {
    throw uploadSizeInvalid(`declared upload size (${declaredBytes} bytes) exceeds the ${maxSizeBytes} byte limit`);
  }

  const bytes = await req.arrayBuffer();
  if (bytes.byteLength === 0) {
    throw invalidInput("upload body is empty");
  }
  if (bytes.byteLength > maxSizeBytes) {
    throw uploadSizeInvalid(`uploaded file size (${bytes.byteLength} bytes) exceeds the ${maxSizeBytes} byte limit`);
  }

  const signed = await gcsSignUpload(env, payload.objectKey, submissionType, matchedFormat.contentType, cfg);

  const gcsRes = await fetch(signed.uploadUrl, {
    method: "PUT",
    headers: signed.uploadHeaders,
    body: bytes,
  });

  if (!gcsRes.ok) {
    const text = await gcsRes.text().catch(() => "");
    console.error(`[uploadProxy] upstream GCS PUT failed for ${payload.objectKey}: ${gcsRes.status} ${text.slice(0, 300)}`);
    throw uploadSizeInvalid(`upstream storage rejected the upload (status ${gcsRes.status})`);
  }

  analytics.noteFrappeCall("internal.upload_proxy.gcs_put");

  return new Response(JSON.stringify({ ok: true }), {
    status: 200,
    headers: { "content-type": "application/json; charset=utf-8" },
  });
}

export const uploadProxyHandlers = { uploadProxy };