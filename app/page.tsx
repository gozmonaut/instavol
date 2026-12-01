import { redirect } from 'next/navigation';
import { getSessionUserId } from '@/lib/currentUser';
import { getLinks } from '@/lib/links';
import { isMember } from '@/lib/members';
import LinksBrowser from '@/app/components/LinksBrowser';

// Without this, Next.js tries to statically prerender this page at build
// time, running getLinks() once and baking that snapshot into the build —
// new/updated links would never show up until the next deploy.
export const dynamic = 'force-dynamic';

export default async function Page() {
  const userId = await getSessionUserId();
  if (!userId) redirect('/login');
  // Both queries at once instead of one after the other. The links are only used for members,
  // and getLinks only ever returns this user's own links.
  const [member, initialLinks] = await Promise.all([isMember(userId), getLinks(userId, {})]);
  // Signed in but never invited.
  if (!member) redirect('/geen-toegang');
  return <LinksBrowser initialLinks={initialLinks} />;
}
