// worker/src/test/support/rsaKeyGen.ts

/**
 * test/support/rsaKeyGen.ts — generates a throwaway RSA keypair at test-run time
 * via WebCrypto itself, exported as real PKCS8 (private) and SPKI (public) PEM.
 *
 * This replaces a previous hand-typed PEM literal in fixtures.ts that turned out
 * to be invalid DER (a transcription error), which broke every test touching GCS
 * signing, GCS metadata lookups, or BigQuery auth with "DataError: Invalid PKCS8
 * input." Generating the key through crypto.subtle and exporting it immediately
 * guarantees the PEM is well-formed, since it never passes through a human typing
 * out base64 by hand.
 *
 * Cached per test-process (module-level singleton promise) so every test file
 * that imports fixtures.ts shares one keypair rather than paying key generation
 * repeatedly.
 */

export interface TestRsaKeypairPem {
  privateKeyPem: string;
  publicKeyPem: string;
}

let cached: Promise<TestRsaKeypairPem> | null = null;

function toPem(der: ArrayBuffer, label: string): string {
  let binary = "";
  const bytes = new Uint8Array(der);
  for (const b of bytes) binary += String.fromCharCode(b);
  const b64 = btoa(binary);
  const lines = b64.match(/.{1,64}/g) ?? [b64];
  return `-----BEGIN ${label}-----\n${lines.join("\n")}\n-----END ${label}-----`;
}

async function generate(): Promise<TestRsaKeypairPem> {
  const keyPair = (await crypto.subtle.generateKey(
    {
      name: "RSASSA-PKCS1-v1_5",
      modulusLength: 2048,
      publicExponent: new Uint8Array([1, 0, 1]),
      hash: "SHA-256",
    },
    true,
    ["sign", "verify"]
  )) as CryptoKeyPair;

  // exportKey's return type is typed as `ArrayBuffer | JsonWebKey` because the
  // overload resolution for the format string isn't narrowed in this lib's
  // type definitions, even though "pkcs8" and "spki" always resolve to
  // ArrayBuffer at runtime (only "jwk" would return JsonWebKey). Cast
  // explicitly rather than widening toPem's parameter type.
  const privateDer = (await crypto.subtle.exportKey("pkcs8", keyPair.privateKey)) as ArrayBuffer;
  const publicDer = (await crypto.subtle.exportKey("spki", keyPair.publicKey)) as ArrayBuffer;

  return {
    privateKeyPem: toPem(privateDer, "PRIVATE KEY"),
    publicKeyPem: toPem(publicDer, "PUBLIC KEY"),
  };
}

/** Returns the shared test keypair, generating it once on first call. */
export function getTestRsaKeypairPem(): Promise<TestRsaKeypairPem> {
  if (!cached) cached = generate();
  return cached;
}