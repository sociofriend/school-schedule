#!/usr/bin/env node
/**
 * Payments backend for Դասացուցակ (School Schedule): StoreKit 2 subscriptions.
 * - Verifies signed transactions the app sends (JWS, Apple Root CA G3 chain, bundle id).
 * - Receives App Store Server Notifications V2 (renewals, expiry, refunds).
 * - Answers "is this user Premium?" by appAccountToken.
 * Store is a cache: the app re-posts Transaction.currentEntitlements on launch, so a lost disk self-heals.
 *
 * Run locally:  npm install && BUNDLE_ID=... node server.js
 * Deploy:       Render (see render.yaml).
 */
const http = require("http");
const fs = require("fs");
const path = require("path");
const { SignedDataVerifier, Environment, VerificationException } = require("@apple/app-store-server-library");

const PORT = Number(process.env.PORT || 8788);
const BUNDLE_ID = process.env.BUNDLE_ID || "com.sociofriend.dasacucak";
const APP_APPLE_ID = process.env.APP_APPLE_ID ? Number(process.env.APP_APPLE_ID) : undefined;
const DATA_FILE = path.join(process.env.DATA_DIR || path.join(__dirname, "data"), "entitlements.json");

const roots = fs.readdirSync(path.join(__dirname, "certs"))
  .filter((f) => f.endsWith(".cer"))
  .map((f) => fs.readFileSync(path.join(__dirname, "certs", f)));

// Production needs the App Store app id; without it only Sandbox (TestFlight / dev builds) is accepted.
const verifiers = [
  APP_APPLE_ID && new SignedDataVerifier(roots, true, Environment.PRODUCTION, BUNDLE_ID, APP_APPLE_ID),
  new SignedDataVerifier(roots, true, Environment.SANDBOX, BUNDLE_ID),
].filter(Boolean);

/** Tries each environment; rethrows the last error if none verifies. */
async function verify(method, jws) {
  let last;
  for (const v of verifiers) {
    try {
      return await v[method](jws);
    } catch (e) {
      last = e;
    }
  }
  throw last;
}

// --- storage: { [originalTransactionId]: Entitlement } ---
fs.mkdirSync(path.dirname(DATA_FILE), { recursive: true });
let store = {};
try {
  store = JSON.parse(fs.readFileSync(DATA_FILE, "utf8"));
} catch {}
const save = () => fs.writeFileSync(DATA_FILE, JSON.stringify(store));

function isActive(e) {
  return !e.revokedAt && (e.expiresAt == null || e.expiresAt > Date.now());
}

function present(e) {
  return e
    ? { active: isActive(e), productId: e.productId, expiresAt: e.expiresAt, environment: e.environment, willRenew: e.willRenew ?? null }
    : { active: false };
}

/** Upserts from a decoded transaction; ignores older updates for the same subscription. */
function upsert(tx, renewal) {
  const id = tx.originalTransactionId;
  const prev = store[id];
  if (prev && prev.signedAt > (tx.signedDate || 0) && !renewal) return prev;
  store[id] = {
    originalTransactionId: id,
    appAccountToken: tx.appAccountToken?.toLowerCase() || prev?.appAccountToken || null,
    productId: tx.productId,
    expiresAt: tx.expiresDate ?? null,
    revokedAt: tx.revocationDate ?? null,
    environment: tx.environment,
    signedAt: Math.max(tx.signedDate || 0, prev?.signedAt || 0),
    willRenew: renewal ? renewal.autoRenewStatus === 1 : prev?.willRenew,
  };
  save();
  return store[id];
}

function bestFor(token) {
  const all = Object.values(store).filter((e) => e.appAccountToken === token);
  return all.find(isActive) || all.sort((a, b) => (b.expiresAt || 0) - (a.expiresAt || 0))[0];
}

// --- http ---
function send(res, status, data) {
  res.writeHead(status, { "Content-Type": "application/json; charset=utf-8" });
  res.end(JSON.stringify(data));
}

function readJSON(req) {
  return new Promise((resolve, reject) => {
    let raw = "";
    req.on("data", (c) => {
      raw += c;
      if (raw.length > 200_000) reject(new Error("Payload too large"));
    });
    req.on("end", () => {
      try {
        resolve(raw ? JSON.parse(raw) : {});
      } catch {
        reject(new Error("Invalid JSON"));
      }
    });
    req.on("error", reject);
  });
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const server = http.createServer(async (req, res) => {
  const url = new URL(req.url, "http://x");
  try {
    if (req.method === "GET" && url.pathname === "/health") return send(res, 200, { ok: true });

    // App → after purchase and on launch, for each Transaction in currentEntitlements: { signedTransaction }.
    if (req.method === "POST" && url.pathname === "/v1/transactions") {
      const { signedTransaction } = await readJSON(req);
      if (typeof signedTransaction !== "string") return send(res, 400, { error: "signedTransaction required" });
      const tx = await verify("verifyAndDecodeTransaction", signedTransaction);
      return send(res, 200, present(upsert(tx)));
    }

    // App / other services → Premium status for the user's appAccountToken.
    const m = url.pathname.match(/^\/v1\/entitlements\/([^/]+)$/);
    if (req.method === "GET" && m) {
      if (!UUID.test(m[1])) return send(res, 400, { error: "appAccountToken must be a UUID" });
      return send(res, 200, present(bestFor(m[1].toLowerCase())));
    }

    // Apple → App Store Server Notifications V2: { signedPayload }.
    if (req.method === "POST" && url.pathname === "/v1/apple/notifications") {
      const { signedPayload } = await readJSON(req);
      if (typeof signedPayload !== "string") return send(res, 400, { error: "signedPayload required" });
      const n = await verify("verifyAndDecodeNotification", signedPayload);
      const d = n.data || {};
      if (d.signedTransactionInfo) {
        const tx = await verify("verifyAndDecodeTransaction", d.signedTransactionInfo);
        const renewal = d.signedRenewalInfo ? await verify("verifyAndDecodeRenewalInfo", d.signedRenewalInfo) : undefined;
        upsert(tx, renewal);
      }
      console.log(`notification ${n.notificationType}${n.subtype ? "/" + n.subtype : ""}`);
      return send(res, 200, { ok: true });
    }

    send(res, 404, { error: "Not found" });
  } catch (e) {
    if (e instanceof VerificationException) {
      // RETRYABLE = Apple's OCSP was unreachable: 503 so the caller (app or Apple) retries.
      const retry = e.status === 2;
      return send(res, retry ? 503 : 401, { error: retry ? "Verification unavailable, retry" : "Invalid signature", status: e.status });
    }
    send(res, 400, { error: e.message });
  }
});

server.listen(PORT, () => console.log(`Դասացուցակ PaymentServer on :${PORT} (bundle ${BUNDLE_ID}, production ${APP_APPLE_ID ? "on" : "off"})`));
