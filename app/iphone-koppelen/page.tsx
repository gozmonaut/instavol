import type { Metadata } from 'next';
import { redirect } from 'next/navigation';
import AuthPage from '@/app/login/AuthPage';
import styles from '@/app/login/login.module.css';
import { appName } from '@/lib/config';
import { getSessionUserId, getUserId } from '@/lib/currentUser';
import { isChallenge } from '@/lib/pairingCodes';
import { isDeviceKind } from '@/lib/shareTokens';
import PairDevice from './PairDevice';

export const metadata: Metadata = {
  title: `iPhone of iPad koppelen · ${appName}`,
};

export const dynamic = 'force-dynamic';

type Query = { [key: string]: string | string[] | undefined };

// Opened by the iOS app. Checks the session itself (proxy.ts lets it through), because after signing in
// the visitor has to come back here with the app's challenge.
export default async function PairDevicePage({ searchParams }: { searchParams: Promise<Query> }) {
  const { apparaat, challenge, code } = await searchParams;
  if (!isDeviceKind(apparaat) || !isChallenge(challenge)) {
    // Versions of the app from before the challenge sent a code of their own.
    const isOldApp = isDeviceKind(apparaat) && challenge === undefined && code !== undefined;
    return (
      <AuthPage>
        <div className={styles.form}>
          <p className={styles.notice}>
            {isOldApp ? 'Werk de Instavol-app bij om te koppelen.' : 'Open deze pagina vanuit de Instavol-app.'}
          </p>
        </div>
      </AuthPage>
    );
  }

  if (!(await getUserId())) {
    if (await getSessionUserId()) redirect('/geen-toegang');
    const here = `/iphone-koppelen?${new URLSearchParams({ apparaat, challenge })}`;
    redirect(`/login?terug=${encodeURIComponent(here)}`);
  }
  return <PairDevice device={apparaat} challenge={challenge} />;
}
