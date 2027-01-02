import { randomUUID } from 'node:crypto';
import { eq } from 'drizzle-orm';
import { POST as postImage } from '@/app/api/links/[id]/image/route';
import { GET } from '@/app/api/links/[id]/photos/[photoId]/route';
import { DELETE as deleteLink } from '@/app/api/links/[id]/route';
import { POST } from '@/app/api/links/route';
import { POST as share } from '@/app/api/share/route';
import { db } from '@/lib/db';
import { addMember } from '@/lib/members';
import { itemPhotos } from '@/lib/photos';
import { linkPhotos, links } from '@/lib/schema';
import { createShareToken } from '@/lib/shareTokens';

vi.mock('next/server', async (importOriginal) => ({
  ...(await importOriginal<object>()),
  after: () => {},
}));
vi.mock('@/lib/processLink', () => ({ processLink: vi.fn().mockResolvedValue(undefined) }));

const ITEM = 'aaaaaaaa-0000-4000-8000-000000000001';
const P1 = 'bbbbbbbb-0000-4000-8000-000000000001';
const P2 = 'bbbbbbbb-0000-4000-8000-000000000002';
const url = (photo: string) => `/api/links/${ITEM}/photos/${photo}`;

function form(itemId: string | null, photoId: string | null, bytes: number[], type = 'image/jpeg') {
  const data = new FormData();
  data.set('file', new File([new Uint8Array(bytes)], 'a.jpg', { type }));
  if (itemId !== null) data.set('itemId', itemId);
  if (photoId !== null) data.set('photoId', photoId);
  return data;
}
const add = (...args: Parameters<typeof form>) => POST(new Request('https://x', { method: 'POST', body: form(...args) }));
const getPhoto = (id: string, photoId: string) => GET(new Request('https://x'), { params: Promise.resolve({ id, photoId }) });
const replaceImage = (id: string) => {
  const data = new FormData();
  data.set('file', new File([new Uint8Array([9])], 'b.jpg', { type: 'image/jpeg' }));
  return postImage(new Request('https://x', { method: 'POST', body: data }), { params: Promise.resolve({ id }) });
};

test('photos with one itemId become one item, in order, and are served', async () => {
  expect((await add(ITEM, P1, [1])).status).toBe(201);
  const body = await (await add(ITEM, P2, [2])).json();
  expect(body).toMatchObject({ id: ITEM, kind: 'image', status: 'done', imageUrl: url(P1), photoUrls: [url(P1), url(P2)] });
  expect(body.title).toMatch(/^Afbeelding \d/);
  expect(await db.select().from(links)).toHaveLength(1);
  const res = await getPhoto(ITEM, P2);
  expect(res.headers.get('content-type')).toBe('image/jpeg');
  expect(new Uint8Array(await res.arrayBuffer())).toEqual(new Uint8Array([2]));
});

test('sending the same photo again changes nothing', async () => {
  await add(ITEM, P1, [1]);
  const again = await add(ITEM, P1, [1]);
  expect(again.status).toBe(201);
  expect((await again.json()).photoUrls).toEqual([url(P1)]);
  expect(await db.select().from(linkPhotos)).toHaveLength(1);
});

test('uppercase ids, as Swift writes them, are the same photo', async () => {
  await add(ITEM, P1, [1]);
  const body = await (await add(ITEM.toUpperCase(), P1.toUpperCase(), [1])).json();
  expect(body.photoUrls).toEqual([url(P1)]);
});

test('the eleventh photo is refused; one of the ten may be sent again', async () => {
  const ids = Array.from({ length: 11 }, () => randomUUID());
  for (const id of ids.slice(0, 10)) expect((await add(ITEM, id, [1])).status).toBe(201);
  expect((await add(ITEM, ids[10], [1])).status).toBe(400);
  expect((await add(ITEM, ids[9], [1])).status).toBe(201);
  expect(await db.select().from(linkPhotos)).toHaveLength(10);
});

test.each([
  ['only an itemId', () => add(ITEM, null, [1])],
  ['only a photoId', () => add(null, P1, [1])],
  ['an itemId that is no uuid', () => add('x', P1, [1])],
  ['a photoId that is no uuid', () => add(ITEM, 'x', [1])],
  ['a wrong file type', () => add(ITEM, P1, [1], 'text/plain')],
])('%s is refused and leaves nothing behind', async (_name, call) => {
  expect((await call()).status).toBe(400);
  expect(await db.select().from(links)).toHaveLength(0);
});

test.each([
  ['a note', { kind: 'note' as const }],
  ['a single image', { kind: 'image' as const, imageUrl: `/api/links/${ITEM}/image` }],
])('a photo cannot be added to %s', async (_name, values) => {
  await db.insert(links).values({ id: ITEM, userId: 'user-a', ...values });
  expect((await add(ITEM, P1, [1])).status).toBe(400);
  expect(await db.select().from(linkPhotos)).toHaveLength(0);
  const [row] = await db.select().from(links).where(eq(links.id, ITEM));
  expect(row.photoUrls).toEqual([]);
});

test('deleting the item deletes its photos', async () => {
  await add(ITEM, P1, [1]);
  await deleteLink(new Request('https://x', { method: 'DELETE' }), { params: Promise.resolve({ id: ITEM }) });
  expect(await db.select().from(linkPhotos)).toHaveLength(0);
});

test('photos shared with a token belong to the owner of the token', async () => {
  await addMember('user-b');
  const token = await createShareToken('user-b');
  const res = await share(
    new Request('https://x/api/share', { method: 'POST', headers: { Authorization: `Bearer ${token}` }, body: form(ITEM, P1, [1]) }),
  );
  expect(res.status).toBe(201);
  expect(await res.json()).toMatchObject({ id: ITEM, userId: 'user-b', photoUrls: [url(P1)] });
});

test('the picture of a collage cannot be replaced', async () => {
  await add(ITEM, P1, [1]);
  await add(ITEM, P2, [2]);
  expect((await replaceImage(ITEM)).status).toBe(400);
  const [row] = await db.select().from(links);
  expect(row.photoUrls).toEqual([url(P1), url(P2)]);
});

test('a collage of which only one photo arrived can have it replaced, like a single image', async () => {
  await add(ITEM, P1, [1]);
  const res = await replaceImage(ITEM);
  expect(res.status).toBe(200);
  const body = await res.json();
  expect(body.photoUrls).toEqual([]);
  expect(body.imageUrl).toMatch(/\/image\?v=\d+$/);
  expect(await db.select().from(linkPhotos)).toHaveLength(0);
});

test('itemPhotos gives the collage, the single picture, or nothing', () => {
  expect(itemPhotos({ imageUrl: null })).toEqual([]);
  expect(itemPhotos({ imageUrl: '/a' })).toEqual(['/a']);
  expect(itemPhotos({ imageUrl: '/a', photoUrls: [] })).toEqual(['/a']);
  expect(itemPhotos({ imageUrl: '/a', photoUrls: ['/a', '/b'] })).toEqual(['/a', '/b']);
});
