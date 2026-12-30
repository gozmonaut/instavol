// @vitest-environment jsdom
import '@testing-library/jest-dom/vitest';
import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import PairDevice from '@/app/iphone-koppelen/PairDevice';

afterEach(() => {
  vi.restoreAllMocks();
});

test('pairing asks for a token and hands it to the app with the code', async () => {
  const fetchMock = vi
    .spyOn(globalThis, 'fetch')
    .mockResolvedValue(new Response(JSON.stringify({ token: 'a+b' }), { status: 200 }));
  const openApp = vi.fn();
  render(<PairDevice device="iphone" code="c&d" openApp={openApp} />);
  await userEvent.click(screen.getByRole('button', { name: 'Koppel dit apparaat' }));
  const [url, init] = fetchMock.mock.calls[0];
  expect(url).toBe('/api/device-token');
  expect(init?.method).toBe('POST');
  expect(JSON.parse(String(init?.body))).toEqual({ device: 'iphone' });
  expect(openApp).toHaveBeenCalledWith('instavol://gekoppeld?token=a%2Bb&code=c%26d');
});

test('a failed request shows an error and does not open the app', async () => {
  vi.spyOn(globalThis, 'fetch').mockResolvedValue(new Response('{}', { status: 401 }));
  const openApp = vi.fn();
  render(<PairDevice device="ipad" code="x" openApp={openApp} />);
  await userEvent.click(screen.getByRole('button', { name: 'Koppel dit apparaat' }));
  expect(await screen.findByRole('alert')).toHaveTextContent('Koppelen is niet gelukt');
  expect(openApp).not.toHaveBeenCalled();
});
