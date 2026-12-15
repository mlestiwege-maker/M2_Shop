// backend/utils/paynow.js
// Paynow (Zimbabwe) integration — the local gateway for EcoCash, OneMoney and
// InnBucks mobile money. Entirely env-gated: without PAYNOW_INTEGRATION_ID /
// PAYNOW_INTEGRATION_KEY every Paynow endpoint responds 503 and the app
// simply doesn't offer those channels (same pattern as Stripe cards).
//
// Protocol (Paynow "initiate transaction" API):
//   POST https://www.paynow.co.zw/interface/initiatetransaction
//   fields: resulturl, returnurl, reference, amount, id, additionalinfo,
//           currency, authemail, status, hash
//   hash = SHA512(concat(all preceding values) + integrationKey), uppercase hex
//   response: key=value&… (status, paynowreference, browserurl, pollurl, hash)
//   poll GET pollurl → status Paid | Awaiting Delivery | Created | Failed …
import crypto from 'node:crypto';

const INITIATE_URL = 'https://www.paynow.co.zw/interface/initiatetransaction';

export const isPaynowConfigured = () =>
  Boolean(process.env.PAYNOW_INTEGRATION_ID && process.env.PAYNOW_INTEGRATION_KEY);

const integrationKey = () => process.env.PAYNOW_INTEGRATION_KEY || '';
const currency = () => (process.env.PAYNOW_CURRENCY || process.env.PAYMENT_CURRENCY || 'USD').toUpperCase();

function hashValues(values) {
  return crypto
    .createHash('sha512')
    .update(values.join('') + integrationKey())
    .digest('hex')
    .toUpperCase();
}

function parseKeyValues(text) {
  const out = {};
  for (const pair of String(text).split('&')) {
    if (!pair) continue;
    const eq = pair.indexOf('=');
    if (eq === -1) continue;
    const key = decodeURIComponent(pair.slice(0, eq));
    const value = decodeURIComponent(pair.slice(eq + 1).replace(/\+/g, ' '));
    out[key.toLowerCase()] = value;
  }
  return out;
}

/**
 * Initiate a Paynow transaction for an order.
 * Returns { paynowReference, browserUrl, pollUrl, instructions }.
 * NOTE: verify against a Paynow sandbox/merchant test account before going
 * live — this implementation follows the documented protocol but has not
 * been exercised against a live Paynow merchant account.
 */
export async function initiatePaynowTransaction({ order, email, returnUrl, resultUrl, method }) {
  const reference = `M2-${String(order._id).slice(-12).toUpperCase()}-${Date.now().toString(36).toUpperCase()}`;
  const fields = {
    resulturl: resultUrl,
    returnurl: returnUrl,
    reference,
    amount: Number(order.total).toFixed(2),
    id: process.env.PAYNOW_INTEGRATION_ID,
    additionalinfo: `M2 Shop order ${String(order._id).slice(-8)} (${method})`,
    currency: currency(),
    authemail: email || 'customer@m2shop.local',
    status: 'Message',
  };
  fields.hash = hashValues(Object.values(fields));

  const response = await fetch(INITIATE_URL, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams(fields),
  });
  const text = await response.text();
  const parsed = parseKeyValues(text);

  if ((parsed.status || '').toLowerCase() !== 'ok') {
    const err = new Error(parsed.error || `Paynow rejected the transaction (status: ${parsed.status || 'unknown'})`);
    err.status = 502;
    throw err;
  }

  return {
    paynowReference: parsed.paynowreference || reference,
    browserUrl: parsed.browserurl || '',
    pollUrl: parsed.pollurl || '',
    instructions: parsed.instructions || '',
    currency: currency(),
  };
}

/** Poll a transaction by its poll URL. Returns the raw status string. */
export async function pollPaynowTransaction(pollUrl) {
  const response = await fetch(pollUrl, { method: 'GET' });
  const text = await response.text();
  const parsed = parseKeyValues(text);
  return {
    status: parsed.status || 'Unknown',
    paynowReference: parsed.paynowreference || '',
    amount: parsed.amount || '',
    raw: parsed,
  };
}

export const paynowCurrency = currency;
