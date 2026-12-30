import { NextResponse } from 'next/server';
import { getUserId } from '@/lib/currentUser';
import { createShareToken, isDeviceKind } from '@/lib/shareTokens';

// Pairing the iOS app: an iPhone and an iPad each get their own token (replacing the earlier one of that
// kind of device). The token is shown once, to the pairing page that hands it to the app.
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
  const device = (body as { device?: unknown } | null)?.device;
  if (!isDeviceKind(device)) {
    return NextResponse.json({ error: 'Unknown device' }, { status: 400 });
  }
  return NextResponse.json({ token: await createShareToken(userId, device) });
}
