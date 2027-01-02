import { NextResponse } from 'next/server';
import { and, eq } from 'drizzle-orm';
import { isUuid } from '@/lib/createItem';
import { getUserId } from '@/lib/currentUser';
import { db } from '@/lib/db';
import { ownedLink } from '@/lib/links';
import { linkPhotos, links } from '@/lib/schema';

// The bytes of one photo of a collage, only for the item's owner: someone else's item counts as not existing.
export async function GET(
  _request: Request,
  { params }: { params: Promise<{ id: string; photoId: string }> },
): Promise<Response> {
  const userId = await getUserId();
  if (!userId) {
    return NextResponse.json({ error: 'Unauthorized' }, { status: 401 });
  }
  const { id, photoId } = await params;

  const valid = isUuid(id) && isUuid(photoId);
  const [owned] = valid ? await db.select({ id: links.id }).from(links).where(ownedLink(userId, id)) : [];
  const [row] = owned
    ? await db.select().from(linkPhotos).where(and(eq(linkPhotos.linkId, id), eq(linkPhotos.id, photoId)))
    : [];
  if (!row) {
    return NextResponse.json({ error: 'Not found' }, { status: 404 });
  }

  return new Response(new Uint8Array(row.data), {
    headers: { 'Content-Type': row.mime, 'Cache-Control': 'private, max-age=31536000, immutable' },
  });
}
