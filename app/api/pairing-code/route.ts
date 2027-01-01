import { NextResponse } from 'next/server';
import { getUserId } from '@/lib/currentUser';
import { createPairingCode, isChallenge } from '@/lib/pairingCodes';
import { isDeviceKind } from '@/lib/shareTokens';

// Pairing the iOS app, step 1: the pairing page gets a one-time code for the signed-in user and hands it to
// the app. The app redeems it at /api/device-token.
export async function POST(request: Request): Promise<Response> {
  const userId = await getUserId();
  if (!userId) {
    return NextResponse.json({ error: 'Unauthorized' }, { status: 401 });
  }

  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return NextResponse.json({ error: 'Invalid JSON body' }, { status: 400 });
  }
  const { device, challenge } = (body ?? {}) as { device?: unknown; challenge?: unknown };
  if (!isDeviceKind(device)) {
    return NextResponse.json({ error: 'Unknown device' }, { status: 400 });
  }
  if (!isChallenge(challenge)) {
    return NextResponse.json({ error: 'Invalid challenge' }, { status: 400 });
  }
  return NextResponse.json({ code: await createPairingCode(userId, device, challenge) });
}
