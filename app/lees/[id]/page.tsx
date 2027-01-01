import type { Metadata } from 'next';
import { notFound, redirect } from 'next/navigation';
import { appName } from '@/lib/config';
import { getSessionUserId, getUserId } from '@/lib/currentUser';
import { db } from '@/lib/db';
import { ownedLink } from '@/lib/links';
import { links } from '@/lib/schema';
import EmbeddedReader from './EmbeddedReader';

export const metadata: Metadata = {
  title: `Lezen · ${appName}`,
};

export const dynamic = 'force-dynamic';

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

// The reader for one item on its own, shown inside the iOS app.
export default async function ReadPage({ params }: { params: Promise<{ id: string }> }) {
  const userId = await getUserId();
  if (!userId) redirect((await getSessionUserId()) ? '/geen-toegang' : '/login');
  const { id } = await params;
  const [link] = UUID.test(id) ? await db.select().from(links).where(ownedLink(userId, id)) : [];
  if (!link) notFound();
  return <EmbeddedReader link={link} />;
}
