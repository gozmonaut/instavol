'use client';

import { useState } from 'react';
import AuthPage from '@/app/login/AuthPage';
import styles from '@/app/login/login.module.css';
import type { DeviceKind } from '@/lib/shareTokens';

const DEVICE_NAMES: Record<DeviceKind, string> = { iphone: 'iPhone', ipad: 'iPad' };

function openInApp(url: string) {
  window.location.assign(url);
}

// A click asks for a one-time code and hands it to the app, which trades it for this device's token. Only the
// app can do that: it needs the secret behind the challenge. This page never sees the token.
export default function PairDevice({
  device,
  challenge,
  openApp = openInApp,
}: {
  device: DeviceKind;
  challenge: string;
  openApp?: (url: string) => void;
}) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function pair() {
    setBusy(true);
    setError(null);
    try {
      const response = await fetch('/api/pairing-code', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ device, challenge }),
      });
      if (!response.ok) throw new Error();
      const { code } = (await response.json()) as { code: string };
      openApp(`instavol://gekoppeld?code=${encodeURIComponent(code)}`);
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
