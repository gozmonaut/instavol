import { returnPath } from '@/lib/returnPath';

test.each(['/iphone-koppelen', '/iphone-koppelen?apparaat=ipad&challenge=abc'])('%s is allowed', (path) => {
  expect(returnPath(path)).toBe(path);
});

test.each([
  undefined,
  ['/iphone-koppelen'],
  '',
  '/',
  '//evil.example',
  'https://evil.example/iphone-koppelen',
  '/iphone-koppelen.evil',
  '/iphone-koppelen/../x',
  '/\\evil.example',
])('%j falls back to the start page', (value) => {
  expect(returnPath(value)).toBe('/');
});
