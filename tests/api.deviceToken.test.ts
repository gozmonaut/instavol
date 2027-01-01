import { POST } from '@/app/api/device-token/route';
import { addMember } from '@/lib/members';
import { createPairingCode } from '@/lib/pairingCodes';
import { createShareToken, userIdForShareToken, type DeviceKind } from '@/lib/shareTokens';
import { signInAs } from '@/tests/helpers/user';

// The example of RFC 7636, appendix B.
const verifier = 'dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk';
const challenge = 'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM';

const post = (body: string) => POST(new Request('https://instavol.example/api/device-token', { method: 'POST', body }));
const redeem = (body: unknown) => post(JSON.stringify(body));

async function pair(device: DeviceKind): Promise<string> {
  const response = await redeem({ code: await createPairingCode('user-a', device, challenge), verifier });
  return (await response.json()).token;
}

// The app has no session: the code and the verifier are what gives access.
beforeEach(async () => {
  await addMember('user-a');
  signInAs(null);
});

test('code and verifier give a token that no cache may keep', async () => {
  const response = await redeem({ code: await createPairingCode('user-a', 'iphone', challenge), verifier });
  expect(response.status).toBe(200);
  expect(response.headers.get('cache-control')).toBe('no-store');
  expect(await userIdForShareToken((await response.json()).token)).toBe('user-a');
});

test('pairing the iPad leaves the iPhone, the Mac and the shortcut paired', async () => {
  const iphone = await pair('iphone');
  const mac = await createShareToken('user-a', 'extension');
  const shortcut = await createShareToken('user-a');
  await pair('ipad');
  for (const token of [iphone, mac, shortcut]) expect(await userIdForShareToken(token)).toBe('user-a');
});

test('pairing the same kind of device again replaces its token', async () => {
  const first = await pair('iphone');
  expect(await userIdForShareToken(first)).toBe('user-a');
  await pair('iphone');
  expect(await userIdForShareToken(first)).toBeNull();
});

test('every refusal looks the same', async () => {
  const code = await createPairingCode('user-a', 'iphone', challenge);
  const refusals = [
    await redeem({ code, verifier: 'wrong' }),
    await redeem({ code: 'unknown', verifier }),
    await redeem(null),
    await redeem({}),
    await redeem({ code: 1, verifier: [] }),
    await post('x{'),
  ];
  for (const response of refusals) {
    expect(response.status).toBe(400);
    expect(await response.json()).toEqual({ error: 'Invalid code' });
  }
});
