import type { Metadata } from 'next';
import { redirect } from 'next/navigation';
import { appName } from '@/lib/config';
import { getSessionUserId, getUserId } from '@/lib/currentUser';
import { returnPath } from '@/lib/returnPath';
import LoginForm from './LoginForm';

export const metadata: Metadata = {
  title: `Inloggen · ${appName}`,
};

// Reads the session, so this page can't be prerendered.
export const dynamic = 'force-dynamic';

export default async function LoginPage({
  searchParams,
}: {
  searchParams: Promise<{ [key: string]: string | string[] | undefined }>;
}) {
  const returnTo = returnPath((await searchParams).terug);
  // Already signed in: straight on, or, for an account that was never invited, to the
  // no-access screen (the static start page would only send it back here).
  if (await getUserId()) redirect(returnTo);
  if (await getSessionUserId()) redirect('/geen-toegang');
  return <LoginForm returnTo={returnTo} />;
}
