import type { Metadata } from 'next';
import { redirect } from 'next/navigation';
import AuthPage from '@/app/login/AuthPage';
import styles from '@/app/login/login.module.css';
import { appName } from '@/lib/config';
import { getSessionUserId, getUserId } from '@/lib/currentUser';
import { isDeviceKind } from '@/lib/shareTokens';
import PairDevice from './PairDevice';

export const metadata: Metadata = {
  title: `iPhone of iPad koppelen · ${appName}`,
};

export const dynamic = 'force-dynamic';

type Query = { [key: string]: string | string[] | undefined };

// Opened by the iOS app. Checks the session itself (proxy.ts lets it through), because after signing in
// the visitor has to come back here with the app's code.
export default async function PairDevicePage({ searchParams }: { searchParams: Promise<Query> }) {
  const { apparaat, code } = await searchParams;
  if (!isDeviceKind(apparaat) || typeof code !== 'string' || !code) {
    return (
      <AuthPage>
        <div className={styles.form}>
          <p className={styles.notice}>Open deze pagina vanuit de Instavol-app.</p>
        </div>
      </AuthPage>
    );
  }

  if (!(await getUserId())) {
    if (await getSessionUserId()) redirect('/geen-toegang');
    const here = `/iphone-koppelen?${new URLSearchParams({ apparaat, code })}`;
    redirect(`/login?terug=${encodeURIComponent(here)}`);
  }
  return <PairDevice device={apparaat} code={code} />;
}
