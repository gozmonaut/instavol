import type { Metadata } from 'next';
import { redirect } from 'next/navigation';
import { appName } from '@/lib/config';
import { getSessionUserId, getUserId } from '@/lib/currentUser';
import LoginForm from './LoginForm';

export const metadata: Metadata = {
  title: `Inloggen · ${appName}`,
};

// Reads the session, so this page can't be prerendered.
export const dynamic = 'force-dynamic';

export default async function LoginPage() {
  // Already signed in: straight to the app, or, for an account that was never invited, to the
  // no-access screen (the static start page would only send it back here).
  if (await getUserId()) redirect('/');
  if (await getSessionUserId()) redirect('/geen-toegang');
  return <LoginForm />;
}
