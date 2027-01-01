// @vitest-environment jsdom
import '@testing-library/jest-dom/vitest';
import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import PairDevice from '@/app/iphone-koppelen/PairDevice';

const challenge = 'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM';

afterEach(() => {
  vi.restoreAllMocks();
});

test('pairing asks for a one-time code and hands only that to the app', async () => {
  const fetchMock = vi
    .spyOn(globalThis, 'fetch')
    .mockResolvedValue(new Response(JSON.stringify({ code: 'a+b' }), { status: 200 }));
  const openApp = vi.fn();
  render(<PairDevice device="iphone" challenge={challenge} openApp={openApp} />);
  await userEvent.click(screen.getByRole('button', { name: 'Koppel dit apparaat' }));
  const [url, init] = fetchMock.mock.calls[0];
  expect(url).toBe('/api/pairing-code');
  expect(init?.method).toBe('POST');
  expect(JSON.parse(String(init?.body))).toEqual({ device: 'iphone', challenge });
  expect(openApp).toHaveBeenCalledWith('instavol://gekoppeld?code=a%2Bb');
});

test('a failed request shows an error and does not open the app', async () => {
  vi.spyOn(globalThis, 'fetch').mockResolvedValue(new Response('{}', { status: 401 }));
  const openApp = vi.fn();
  render(<PairDevice device="ipad" challenge={challenge} openApp={openApp} />);
  await userEvent.click(screen.getByRole('button', { name: 'Koppel dit apparaat' }));
  expect(await screen.findByRole('alert')).toHaveTextContent('Koppelen is niet gelukt');
  expect(openApp).not.toHaveBeenCalled();
});
