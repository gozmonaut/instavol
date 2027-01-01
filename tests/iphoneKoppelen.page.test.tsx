import { renderToStaticMarkup } from 'react-dom/server';
import PairDevicePage from '@/app/iphone-koppelen/page';
import LoginPage from '@/app/login/page';
import { signInAs } from '@/tests/helpers/user';

// Like Next's own redirect: throws, so nothing after it runs.
vi.mock('next/navigation', () => ({
  redirect: (url: string) => {
    throw new Error(`redirect ${url}`);
  },
  useRouter: () => ({ replace: () => {} }),
}));
vi.mock('@/lib/auth/client', () => ({ authClient: {} }));

const challenge = 'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM';
const open = (query: Record<string, string | string[]>) => PairDevicePage({ searchParams: Promise.resolve(query) });
const login = (query: Record<string, string>) => LoginPage({ searchParams: Promise.resolve(query) });

test('signed in: the button to pair', async () => {
  expect(renderToStaticMarkup(await open({ apparaat: 'ipad', challenge }))).toContain('Koppel dit apparaat');
});

test('signed out: to the login screen, and back here afterwards', async () => {
  signInAs(null);
  await expect(open({ apparaat: 'iphone', challenge })).rejects.toThrow(
    `redirect /login?terug=%2Fiphone-koppelen%3Fapparaat%3Diphone%26challenge%3D${challenge}`,
  );
});

test('an account that was never invited goes to the no-access screen', async () => {
  signInAs('user-c', { member: false });
  await expect(open({ apparaat: 'iphone', challenge })).rejects.toThrow('redirect /geen-toegang');
});

test.each([
  {},
  { apparaat: 'extension', challenge },
  { apparaat: 'extension', code: 'x' },
  { apparaat: 'ipad' },
  { apparaat: 'ipad', challenge: 'x' },
  { apparaat: 'ipad', challenge: [challenge, challenge] },
])(
  'opened without the app (%j): no button',
  async (query) => {
    const html = renderToStaticMarkup(await open(query as Record<string, string | string[]>));
    expect(html).toContain('Open deze pagina vanuit de Instavol-app.');
    expect(html).not.toContain('<button');
  },
);

test('opened by a version of the app from before the challenge: asks to update it, no button', async () => {
  const html = renderToStaticMarkup(await open({ apparaat: 'iphone', code: 'x' }));
  expect(html).toContain('Werk de Instavol-app bij om te koppelen.');
  expect(html).not.toContain('<button');
});

test('login page, already signed in: straight back to pairing, never to another site', async () => {
  await expect(login({ terug: '/iphone-koppelen?apparaat=ipad&challenge=x' })).rejects.toThrow(
    'redirect /iphone-koppelen?apparaat=ipad&challenge=x',
  );
  await expect(login({ terug: 'https://evil.example' })).rejects.toThrow(/^redirect \/$/);
});
