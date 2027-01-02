import { randomUUID } from 'node:crypto';
import { eq, sql } from 'drizzle-orm';
import { normalizeCategory } from '@/lib/categories';
import { db } from '@/lib/db';
import { getCategoriesByUsage, ownedLink } from '@/lib/links';
import { MAX_PHOTOS } from '@/lib/photos';
import { linkImages, linkPhotos, links, type LinkRow } from '@/lib/schema';

// Vercel Functions accept request bodies up to 4.5 MB.
export const MAX_IMAGE_BYTES = 4 * 1024 * 1024;
export const MAX_NOTE_LENGTH = 2000;
const MAX_TITLE_LENGTH = 200;
const MAX_NOTE_TITLE = 60;
export const NOTES_CATEGORY = 'Notities';

const IMAGE_TYPES = new Set(['image/png', 'image/jpeg', 'image/webp', 'image/heic']);

export class ItemInputError extends Error {}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export function isUuid(value: unknown): value is string {
  return typeof value === 'string' && UUID.test(value);
}

function cleanTitle(title: unknown): string | null {
  if (typeof title !== 'string') return null;
  const trimmed = title.trim().slice(0, MAX_TITLE_LENGTH);
  return trimmed || null;
}

function defaultImageTitle(): string {
  const date = new Intl.DateTimeFormat('nl-NL', { day: 'numeric', month: 'short', year: 'numeric' }).format(new Date());
  return `Afbeelding ${date}`;
}

function checkImage(bytes: Buffer, mimeType: string): string {
  const mime = mimeType.toLowerCase();
  if (!IMAGE_TYPES.has(mime)) throw new ItemInputError('Unsupported image type');
  if (bytes.length === 0) throw new ItemInputError('Empty file');
  if (bytes.length > MAX_IMAGE_BYTES) throw new ItemInputError('Image too large');
  return mime;
}

// An uploaded image or screenshot: stored as it is, no processing.
export async function createImageItem(
  userId: string,
  input: { bytes: Buffer; mime: string; title?: unknown },
): Promise<LinkRow> {
  const mime = checkImage(input.bytes, input.mime);

  const id = randomUUID();
  const [row] = await db
    .insert(links)
    .values({
      id,
      userId,
      kind: 'image',
      title: cleanTitle(input.title) ?? defaultImageTitle(),
      status: 'done',
      imageUrl: `/api/links/${id}/image`,
    })
    .returning();
  await db.insert(linkImages).values({ linkId: id, mime, data: input.bytes });
  return row;
}

// One photo of a collage. Photos saved together arrive one by one (see MAX_IMAGE_BYTES) with the same itemId:
// the first makes the item, the others join it. The sender makes up both ids, so a photo whose answer got
// lost can be sent again. Without a transaction (Neon's HTTP driver has none), every step is safe to repeat.
export async function addGroupPhoto(
  userId: string,
  input: { itemId: unknown; photoId: unknown; bytes: Buffer; mime: string; title?: unknown },
): Promise<LinkRow> {
  if (!isUuid(input.itemId) || !isUuid(input.photoId)) throw new ItemInputError('itemId and photoId must be uuids');
  const mime = checkImage(input.bytes, input.mime);
  const itemId = input.itemId.toLowerCase();
  const photoId = input.photoId.toLowerCase();
  const url = `/api/links/${itemId}/photos/${photoId}`;

  await db
    .insert(links)
    .values({ id: itemId, userId, kind: 'image', title: cleanTitle(input.title) ?? defaultImageTitle(), status: 'done' })
    .onConflictDoNothing();
  const [item] = await db.select().from(links).where(ownedLink(userId, itemId));
  // Someone else's item, a link or note, or a picture that was saved on its own.
  if (!item || item.kind !== 'image' || (item.imageUrl && item.photoUrls.length === 0)) {
    throw new ItemInputError('Not a collage');
  }
  if (item.photoUrls.length >= MAX_PHOTOS && !item.photoUrls.includes(url)) throw new ItemInputError('Too many photos');

  await db.insert(linkPhotos).values({ linkId: itemId, id: photoId, mime, data: input.bytes }).onConflictDoNothing();
  const [row] = await db
    .update(links)
    .set({
      photoUrls: sql`case when ${url}::text = any(${links.photoUrls}) then ${links.photoUrls} else array_append(${links.photoUrls}, ${url}::text) end`,
      imageUrl: sql`coalesce(${links.imageUrl}, ${url}::text)`,
      updatedAt: new Date(),
    })
    .where(ownedLink(userId, itemId))
    .returning();
  if (!row) throw new ItemInputError('Not a collage');
  return row;
}

// Adds a picture to a note afterwards, or replaces the picture of a note or an uploaded image.
// Returns null when the item doesn't exist or belongs to someone else. Links keep the thumbnail of their page.
export async function setItemImage(
  userId: string,
  id: string,
  input: { bytes: Buffer; mime: string },
): Promise<LinkRow | null> {
  const [existing] = await db.select().from(links).where(ownedLink(userId, id));
  if (!existing) return null;
  if (existing.kind === 'link') throw new ItemInputError('A link keeps the image of its page');
  if (existing.photoUrls.length > 1) throw new ItemInputError('A collage keeps its photos');
  const mime = checkImage(input.bytes, input.mime);

  await db
    .insert(linkImages)
    .values({ linkId: id, mime, data: input.bytes })
    .onConflictDoUpdate({ target: linkImages.linkId, set: { mime, data: input.bytes, updatedAt: new Date() } });
  // The version in the url makes browsers fetch a replaced picture again (the route caches it for a year).
  const [row] = await db
    .update(links)
    .set({ imageUrl: `/api/links/${id}/image?v=${Date.now()}`, photoUrls: [], updatedAt: new Date() })
    .where(ownedLink(userId, id))
    .returning();
  // A collage of which only one photo arrived is an ordinary picture from now on.
  if (existing.photoUrls.length) await db.delete(linkPhotos).where(eq(linkPhotos.linkId, id));
  return row;
}

// Takes the picture off a note. An uploaded image is nothing without it, so that one stays.
export async function removeItemImage(userId: string, id: string): Promise<LinkRow | null> {
  const [existing] = await db.select().from(links).where(ownedLink(userId, id));
  if (!existing) return null;
  if (existing.kind !== 'note') throw new ItemInputError('Only a note can lose its image');

  await db.delete(linkImages).where(eq(linkImages.linkId, id));
  const [row] = await db
    .update(links)
    .set({ imageUrl: null, updatedAt: new Date() })
    .where(ownedLink(userId, id))
    .returning();
  return row;
}

// The first line of a note, as a name for its card.
function noteTitle(text: string): string {
  const line = text.split('\n')[0].trim();
  return line.length > MAX_NOTE_TITLE ? `${line.slice(0, MAX_NOTE_TITLE).trimEnd()}…` : line;
}

// A loose note: its text becomes the item's first note. Nothing is sent to Gemini; the name is the first
// line of the text and the category is "Notities", both changeable afterwards.
export async function createNoteItem(userId: string, input: { text: unknown; title?: unknown }): Promise<LinkRow> {
  const text = typeof input.text === 'string' ? input.text.trim() : '';
  if (!text) throw new ItemInputError('text is required');
  if (text.length > MAX_NOTE_LENGTH) throw new ItemInputError('text is too long');

  const [row] = await db
    .insert(links)
    .values({
      userId,
      kind: 'note',
      title: cleanTitle(input.title) ?? noteTitle(text),
      category: normalizeCategory(NOTES_CATEGORY, await getCategoriesByUsage(userId)) ?? NOTES_CATEGORY,
      status: 'done',
      notes: [{ id: randomUUID(), text, createdAt: new Date().toISOString() }],
    })
    .returning();
  return row;
}
