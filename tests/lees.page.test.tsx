import LeesPage from '@/app/lees/[id]/page';
import { db } from '@/lib/db';
import { links } from '@/lib/schema';
import { signInAs } from '@/tests/helpers/user';

// Like Next's own redirect and notFound: they throw, so nothing after them runs.
vi.mock('next/navigation', () => ({
  redirect: (url: string) => {
    throw new Error(`redirect ${url}`);
  },
  notFound: () => {
    throw new Error('notFound');
  },
}));

const open = (id: string) => LeesPage({ params: Promise.resolve({ id }) });
const save = async (userId: string) =>
  (await db.insert(links).values({ userId, url: 'https://a.example', title: 'Artikel A' }).returning())[0];

test('shows your own item', async () => {
  const row = await save('user-a');
  expect((await open(row.id)).props.link).toMatchObject({ id: row.id, title: 'Artikel A' });
});

test("someone else's item does not exist", async () => {
  const row = await save('user-b');
  await expect(open(row.id)).rejects.toThrow('notFound');
});

test('an id that is no uuid does not exist', async () => {
  await expect(open('zomaar')).rejects.toThrow('notFound');
});

test('signed out: to the login screen', async () => {
  signInAs(null);
  await expect(open('zomaar')).rejects.toThrow('redirect /login');
});

test('an account that was never invited goes to the no-access screen', async () => {
  signInAs('user-c', { member: false });
  await expect(open('zomaar')).rejects.toThrow('redirect /geen-toegang');
});
