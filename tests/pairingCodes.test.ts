import { db } from '@/lib/db';
import { addMember } from '@/lib/members';
import { createPairingCode, isChallenge, redeemPairingCode } from '@/lib/pairingCodes';
import { pairingCodes } from '@/lib/schema';
import { createShareToken, userIdForShareToken } from '@/lib/shareTokens';

// The example of RFC 7636, appendix B.
const verifier = 'dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk';
const challenge = 'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM';

beforeEach(async () => {
  await addMember('user-a');
});

afterEach(() => {
  vi.useRealTimers();
});

test('the right code and secret give a token for the account that made the code', async () => {
  const token = await redeemPairingCode(await createPairingCode('user-a', 'iphone', challenge), verifier);
  expect(await userIdForShareToken(token!)).toBe('user-a');
});

test('a code works once, and trying it again leaves the token alone', async () => {
  const code = await createPairingCode('user-a', 'iphone', challenge);
  const token = await redeemPairingCode(code, verifier);
  expect(await redeemPairingCode(code, verifier)).toBeNull();
  expect(await userIdForShareToken(token!)).toBe('user-a');
});

test('two attempts at the same moment give one token', async () => {
  const code = await createPairingCode('user-a', 'iphone', challenge);
  const results = await Promise.all([redeemPairingCode(code, verifier), redeemPairingCode(code, verifier)]);
  expect(results.filter((token) => token !== null)).toHaveLength(1);
});

test('a wrong secret uses up the code', async () => {
  const code = await createPairingCode('user-a', 'iphone', challenge);
  expect(await redeemPairingCode(code, 'wrong')).toBeNull();
  expect(await redeemPairingCode(code, verifier)).toBeNull();
});

test('an unknown code gives nothing', async () => {
  expect(await redeemPairingCode('unknown', verifier)).toBeNull();
});

test.each([
  ['1:59', 119, true],
  ['2:01', 121, false],
])('after %s minutes', async (_label, seconds, works) => {
  // Only the clock: the test database needs real timers.
  vi.useFakeTimers({ toFake: ['Date'] });
  const code = await createPairingCode('user-a', 'iphone', challenge);
  vi.setSystemTime(Date.now() + seconds * 1000);
  expect((await redeemPairingCode(code, verifier)) !== null).toBe(works);
});

test('a new code replaces the earlier one for the same kind of device', async () => {
  const first = await createPairingCode('user-a', 'iphone', challenge);
  const second = await createPairingCode('user-a', 'iphone', challenge);
  expect(await redeemPairingCode(first, verifier)).toBeNull();
  expect(await redeemPairingCode(second, verifier)).not.toBeNull();
});

test('an iPhone and an iPad can be paired at the same time', async () => {
  const iphone = await createPairingCode('user-a', 'iphone', challenge);
  const ipad = await createPairingCode('user-a', 'ipad', challenge);
  const tokens = [await redeemPairingCode(iphone, verifier), await redeemPairingCode(ipad, verifier)];
  for (const token of tokens) expect(await userIdForShareToken(token!)).toBe('user-a');
});

test('the earlier token works until the code is redeemed', async () => {
  const earlier = await createShareToken('user-a', 'iphone');
  const code = await createPairingCode('user-a', 'iphone', challenge);
  expect(await userIdForShareToken(earlier)).toBe('user-a');
  await redeemPairingCode(code, verifier);
  expect(await userIdForShareToken(earlier)).toBeNull();
});

test('the code itself is not stored', async () => {
  const code = await createPairingCode('user-a', 'iphone', challenge);
  const rows = await db.select().from(pairingCodes);
  expect(rows).toHaveLength(1);
  expect(JSON.stringify(rows)).not.toContain(code);
});

test('a challenge is a SHA-256 in base64url', () => {
  expect(isChallenge(challenge)).toBe(true);
  for (const value of ['', challenge.slice(1), `+${challenge.slice(1)}`, `${challenge}\n`, [challenge], undefined]) {
    expect(isChallenge(value)).toBe(false);
  }
});
