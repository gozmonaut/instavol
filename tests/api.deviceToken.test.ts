import { POST } from '@/app/api/device-token/route';
import { addMember } from '@/lib/members';
import { createShareToken, userIdForShareToken } from '@/lib/shareTokens';
import { signInAs } from '@/tests/helpers/user';

const pair = (body: unknown) =>
  POST(new Request('https://instavol.example/api/device-token', { method: 'POST', body: JSON.stringify(body) }));

test.each(['iphone', 'ipad'])('pairing an %s returns a token for your own account', async (device) => {
  await addMember('user-a');
  const { token } = await (await pair({ device })).json();
  expect(await userIdForShareToken(token)).toBe('user-a');
});

test('pairing the iPad leaves the iPhone, the Mac and the shortcut paired', async () => {
  await addMember('user-a');
  const { token: iphone } = await (await pair({ device: 'iphone' })).json();
  const mac = await createShareToken('user-a', 'extension');
  const shortcut = await createShareToken('user-a');
  await pair({ device: 'ipad' });
  for (const token of [iphone, mac, shortcut]) expect(await userIdForShareToken(token)).toBe('user-a');
});

test('pairing the same kind of device again replaces its token', async () => {
  await addMember('user-a');
  const { token: first } = await (await pair({ device: 'iphone' })).json();
  await pair({ device: 'iphone' });
  expect(await userIdForShareToken(first)).toBeNull();
});

test.each([{ device: 'extension' }, { device: 'shortcut' }, {}, null])('%j is not a device', async (body) => {
  expect((await pair(body)).status).toBe(400);
});

test('a body that is not JSON is refused', async () => {
  const request = new Request('https://instavol.example/api/device-token', { method: 'POST', body: 'x{' });
  expect((await POST(request)).status).toBe(400);
});

test('signed out: no token', async () => {
  signInAs(null);
  expect((await pair({ device: 'iphone' })).status).toBe(401);
});
