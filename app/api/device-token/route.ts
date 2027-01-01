import { NextResponse } from 'next/server';
import { redeemPairingCode } from '@/lib/pairingCodes';

// Pairing the iOS app, step 2: the app itself trades its code and verifier for this device's token (replacing
// the earlier one of that kind of device). There is no session here, and every refusal looks the same.
export async function POST(request: Request): Promise<Response> {
  const body: unknown = await request.json().catch(() => null);
  const { code, verifier } = (body ?? {}) as { code?: unknown; verifier?: unknown };
  const token = typeof code === 'string' && typeof verifier === 'string' ? await redeemPairingCode(code, verifier) : null;
  if (!token) {
    return NextResponse.json({ error: 'Invalid code' }, { status: 400 });
  }
  return NextResponse.json({ token }, { headers: { 'Cache-Control': 'no-store' } });
}
