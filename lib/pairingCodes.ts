import { createHash, randomBytes } from 'node:crypto';
import { eq } from 'drizzle-orm';
import { db } from '@/lib/db';
import { pairingCodes } from '@/lib/schema';
import { createShareToken, type DeviceKind } from '@/lib/shareTokens';

// Pairing the iOS app (PKCE, RFC 7636). The app keeps a secret, the verifier, and sends along only its hash,
// the challenge. Whoever intercepts the code on its way back to the app can't redeem it without the verifier.

const LIFETIME_MS = 2 * 60 * 1000;

function sha256(value: string): string {
  return createHash('sha256').update(value).digest('base64url');
}

export function isChallenge(value: unknown): value is string {
  return typeof value === 'string' && /^[A-Za-z0-9_-]{43}$/.test(value);
}

export async function createPairingCode(userId: string, kind: DeviceKind, challenge: string): Promise<string> {
  const code = randomBytes(32).toString('base64url');
  const fresh = { codeHash: sha256(code), challenge, expiresAt: new Date(Date.now() + LIFETIME_MS) };
  await db
    .insert(pairingCodes)
    .values({ userId, kind, ...fresh })
    .onConflictDoUpdate({ target: [pairingCodes.userId, pairingCodes.kind], set: fresh });
  return code;
}

// The device's new share token, or null when the code is unknown, used, expired or not this app's.
// Deleting comes first, in one statement: every attempt uses up the code, also two at the same moment.
export async function redeemPairingCode(code: string, verifier: string): Promise<string | null> {
  const [row] = await db.delete(pairingCodes).where(eq(pairingCodes.codeHash, sha256(code))).returning();
  if (!row || row.expiresAt.getTime() <= Date.now() || row.challenge !== sha256(verifier)) return null;
  return createShareToken(row.userId, row.kind as DeviceKind);
}
