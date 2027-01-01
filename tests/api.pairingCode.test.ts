import { POST } from '@/app/api/pairing-code/route';
import { addMember } from '@/lib/members';
import { redeemPairingCode } from '@/lib/pairingCodes';
import { userIdForShareToken } from '@/lib/shareTokens';
import { signInAs } from '@/tests/helpers/user';

// The example of RFC 7636, appendix B.
const verifier = 'dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk';
const challenge = 'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM';

const post = (body: string) => POST(new Request('https://instavol.example/api/pairing-code', { method: 'POST', body }));
const ask = (body: unknown) => post(JSON.stringify(body));

test.each(['iphone', 'ipad'])('the code for an %s can be redeemed for a token of your own account', async (device) => {
  await addMember('user-a');
  const response = await ask({ device, challenge });
  expect(response.status).toBe(200);
  const { code } = await response.json();
  const token = await redeemPairingCode(code, verifier);
  expect(await userIdForShareToken(token!)).toBe('user-a');
});

test('signed out: no code', async () => {
  signInAs(null);
  expect((await ask({ device: 'iphone', challenge })).status).toBe(401);
});

test.each([{ device: 'extension', challenge }, { device: 'shortcut', challenge }, { challenge }, null])(
  '%j is not a device',
  async (body) => {
    const response = await ask(body);
    expect(response.status).toBe(400);
    expect(await response.json()).toEqual({ error: 'Unknown device' });
  },
);

test.each([undefined, '', 'short', [challenge], 1])('challenge %j is refused', async (value) => {
  const response = await ask({ device: 'iphone', challenge: value });
  expect(response.status).toBe(400);
  expect(await response.json()).toEqual({ error: 'Invalid challenge' });
});

test('a body that is not JSON is refused', async () => {
  const response = await post('x{');
  expect(response.status).toBe(400);
  expect(await response.json()).toEqual({ error: 'Invalid JSON body' });
});
