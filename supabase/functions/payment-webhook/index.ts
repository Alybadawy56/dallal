// Payment gateway webhook → records a paid contact unlock.
//
// The only writer of payments/contact_unlocks. It runs with the database
// connection (service role), so it must trust nothing in the request until
// the signature is verified.
//
// Gateway specifics differ (Moyasar sends a secret_token in the body, Tap
// signs with a hashstring header, HyperPay encrypts the body). This version
// expects an HMAC-SHA256 hex signature of the raw body in
// `x-webhook-signature`; adapt verifySignature() to the chosen gateway.
//
// Env: WEBHOOK_SECRET, SUPABASE_DB_URL (provided by Supabase).
//
// STATUS: written 2026-12-26, not yet deployed or tested.

import postgres from "npm:postgres@3.4.5";

const sql = postgres(Deno.env.get("SUPABASE_DB_URL")!, { prepare: false });
const secret = Deno.env.get("WEBHOOK_SECRET")!;

async function verifySignature(body: string, signature: string | null): Promise<boolean> {
  if (!signature || !secret) return false;
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const mac = new Uint8Array(
    await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(body)),
  );
  const expected = Array.from(mac, (b) => b.toString(16).padStart(2, "0")).join("");
  // Constant-time comparison.
  if (expected.length !== signature.length) return false;
  let diff = 0;
  for (let i = 0; i < expected.length; i++) {
    diff |= expected.charCodeAt(i) ^ signature.charCodeAt(i);
  }
  return diff === 0;
}

const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response("method not allowed", { status: 405 });

  const body = await req.text();
  if (body.length > 64 * 1024) return new Response("too large", { status: 413 });
  if (!(await verifySignature(body, req.headers.get("x-webhook-signature")))) {
    return new Response("invalid signature", { status: 401 });
  }

  let event: {
    id?: string;
    status?: string;
    amount?: number;
    metadata?: { kind?: string; request_id?: string; seller_id?: string };
  };
  try {
    event = JSON.parse(body);
  } catch {
    return new Response("bad json", { status: 400 });
  }

  const m = event.metadata ?? {};
  if (
    event.status !== "paid" ||
    m.kind !== "unlock" ||
    typeof event.id !== "string" ||
    !Number.isInteger(event.amount) ||
    !uuid.test(m.request_id ?? "") ||
    !uuid.test(m.seller_id ?? "")
  ) {
    // Acknowledge events we don't act on so the gateway stops retrying.
    return new Response("ignored", { status: 200 });
  }

  try {
    await sql`
      select private.confirm_unlock(
        ${m.request_id}::uuid, ${m.seller_id}::uuid, 'gateway',
        ${event.id}, ${"unlock:" + event.id}, ${event.amount}::int)`;
  } catch (e) {
    console.error("confirm_unlock failed", (e as Error).message);
    return new Response("rejected", { status: 422 });
  }
  return new Response("ok", { status: 200 });
});
