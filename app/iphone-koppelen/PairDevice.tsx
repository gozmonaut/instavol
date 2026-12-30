'use client';

import { useState } from 'react';
import AuthPage from '@/app/login/AuthPage';
import styles from '@/app/login/login.module.css';
import type { DeviceKind } from '@/lib/shareTokens';

const DEVICE_NAMES: Record<DeviceKind, string> = { iphone: 'iPhone', ipad: 'iPad' };

function openInApp(url: string) {
  window.location.assign(url);
}

// A click makes this device's own token and hands it to the app, together with the code the app sent along;
// the app only accepts the token with that code. The token is never shown or stored here.
export default function PairDevice({
  device,
  code,
  openApp = openInApp,
}: {
  device: DeviceKind;
  code: string;
  openApp?: (url: string) => void;
}) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function pair() {
    setBusy(true);
    setError(null);
    try {
      const response = await fetch('/api/device-token', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ device }),
      });
      if (!response.ok) throw new Error();
      const { token } = (await response.json()) as { token: string };
      openApp(`instavol://gekoppeld?token=${encodeURIComponent(token)}&code=${encodeURIComponent(code)}`);
    } catch {
      setError('Koppelen is niet gelukt, probeer het opnieuw');
    }
    setBusy(false);
  }

  return (
    <AuthPage>
      <div className={styles.form}>
        <p className={styles.notice}>
          Koppel deze {DEVICE_NAMES[device]} aan je account. Een eerder gekoppelde {DEVICE_NAMES[device]} werkt daarna
          niet meer.
        </p>
        {error && (
          <p role="alert" className={styles.error}>
            {error}
          </p>
        )}
        <button type="button" className={styles.submit} disabled={busy} onClick={pair}>
          {busy ? 'Bezig…' : 'Koppel dit apparaat'}
        </button>
      </div>
    </AuthPage>
  );
}
