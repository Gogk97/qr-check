// ============================================================================
// Supabase Edge Function: admob-ssv
// ----------------------------------------------------------------------------
// Penerima callback Server-Side Verification (SSV) AdMob untuk rewarded ad.
//
// Alur:
//   1. AdMob memanggil GET <function-url>?ad_network=...&transaction_id=...
//      &user_id=<supabase-uid>&custom_data=quota_reward&signature=...&key_id=...
//   2. Tanda tangan ECDSA (SHA-256, DER) diverifikasi dengan public key resmi
//      Google: https://www.gstatic.com/admob/reward/verifier-keys.json
//   3. Bila valid & custom_data = 'quota_reward', kuota +1 diberikan lewat RPC
//      `claim_ad_reward_for` (service_role). Idempoten per transaction_id.
//
// Deploy tanpa JWT Supabase (yang memanggil Google, bukan pengguna):
//   npx supabase functions deploy admob-ssv --no-verify-jwt
//
// URL ini yang dipasang di AdMob → Ad units → rewarded → Server-side
// verification URL.
// ============================================================================

import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.4";

const KEYS_URL = "https://www.gstatic.com/admob/reward/verifier-keys.json";
const QUOTA_REWARD_TAG = "quota_reward";

/** Uint8Array -> ArrayBuffer murni (aman untuk BufferSource WebCrypto). */
function toArrayBuffer(u8: Uint8Array): ArrayBuffer {
  return u8.buffer.slice(u8.byteOffset, u8.byteOffset + u8.byteLength) as ArrayBuffer;
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

/** Dekoder base64/base64url yang toleran (Google memakai keduanya). */
function b64ToBytes(input: string): Uint8Array {
  const s = input.replace(/-/g, "+").replace(/_/g, "/").replace(/\s/g, "");
  const pad = s.length % 4 === 0 ? "" : "=".repeat(4 - (s.length % 4));
  const bin = atob(s + pad);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

/** WebCrypto menuntut signature P1363 (r||s), Google mengirim DER. */
function derToP1363(der: Uint8Array): Uint8Array {
  let i = 0;
  if (der[i++] !== 0x30) throw new Error("DER: bukan SEQUENCE");
  let len = der[i++];
  if (len & 0x80) {
    const n = len & 0x7f;
    len = 0;
    for (let k = 0; k < n; k++) len = (len << 8) | der[i++];
  }
  if (der[i++] !== 0x02) throw new Error("DER: r bukan INTEGER");
  const rLen = der[i++];
  let r = der.slice(i, i + rLen);
  i += rLen;
  if (der[i++] !== 0x02) throw new Error("DER: s bukan INTEGER");
  const sLen = der[i++];
  let s = der.slice(i, i + sLen);

  while (r.length > 32 && r[0] === 0) r = r.slice(1);
  while (s.length > 32 && s[0] === 0) s = s.slice(1);

  const out = new Uint8Array(64);
  out.set(r, 32 - r.length);
  out.set(s, 64 - s.length);
  return out;
}

async function loadPublicKey(keyId: string): Promise<CryptoKey | null> {
  const res = await fetch(KEYS_URL, { headers: { "Cache-Control": "no-cache" } });
  if (!res.ok) return null;
  const data = await res.json();
  const entry = (data.keys ?? []).find(
    (k: { keyId?: number | string }) => String(k.keyId) === String(keyId),
  );
  if (!entry?.base64) return null;
  const der = toArrayBuffer(b64ToBytes(entry.base64));
  return await crypto.subtle.importKey(
    "spki",
    der,
    { name: "ECDSA", namedCurve: "P-256" },
    false,
    ["verify"],
  );
}

Deno.serve(async (req: Request) => {
  const url = new URL(req.url);
  const query = url.search.startsWith("?") ? url.search.slice(1) : url.search;

  // Health check / pembukaan URL di browser.
  if (!query) return json({ ok: true, service: "admob-ssv" });

  const signature = url.searchParams.get("signature") ?? "";
  const keyId = url.searchParams.get("key_id") ?? "";
  const sigIndex = query.indexOf("&signature=");

  if (!signature || !keyId || sigIndex < 0) {
    return json({ ok: false, error: "missing_signature" }, 400);
  }

  // Pesan yang ditandatangani = query string tanpa `signature` & `key_id`.
  const message = query.slice(0, sigIndex);

  let verified = false;
  try {
    const key = await loadPublicKey(keyId);
    if (key) {
      const sig = toArrayBuffer(derToP1363(b64ToBytes(signature)));
      verified = await crypto.subtle.verify(
        { name: "ECDSA", hash: "SHA-256" },
        key,
        sig,
        toArrayBuffer(new TextEncoder().encode(message)),
      );
    }
  } catch (_e) {
    verified = false;
  }

  if (!verified) return json({ ok: false, error: "invalid_signature" }, 403);

  const transactionId = url.searchParams.get("transaction_id") ?? "";
  const userId = url.searchParams.get("user_id") ?? "";
  const customData = url.searchParams.get("custom_data") ?? "";

  // Bukan reward kuota (mis. rewarded untuk fitur lain) → akui tanpa efek.
  if (customData !== QUOTA_REWARD_TAG) {
    return json({ ok: true, ignored: "custom_data_mismatch" });
  }
  if (!userId) return json({ ok: true, ignored: "missing_user_id" });

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL") ?? "",
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "",
  );

  const { data, error } = await supabase.rpc("claim_ad_reward_for", {
    p_user: userId,
    p_ref_id: transactionId || null,
  });

  if (error) {
    console.error("admob_ssv_rpc_error", error.message);
    return json({ ok: false, error: "rpc_failed" }, 500);
  }

  return json({ ok: true, result: data });
});
