const PAIR_PATH = '/iphone-koppelen';

// Where to go after signing in. Only the pairing page may ask to be returned to, so a crafted login link
// can't send anyone to another site.
export function returnPath(value: unknown): string {
  if (typeof value !== 'string') return '/';
  return value === PAIR_PATH || value.startsWith(`${PAIR_PATH}?`) ? value : '/';
}
