// @vitest-environment jsdom
import '@testing-library/jest-dom/vitest';
import { render, screen, waitFor } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import EmbeddedReader from '@/app/lees/[id]/EmbeddedReader';
import type { LinkRow } from '@/lib/schema';

const link: LinkRow = {
  id: '1',
  userId: 'user-a',
  kind: 'link',
  url: 'https://www.a.example/x',
  title: 'Artikel A',
  status: 'done',
  summary: null,
  category: 'Tech',
  errorMessage: null,
  tags: ['swift'],
  notes: [],
  highlights: [],
  imageUrl: null,
  photoUrls: [],
  byline: null,
  publishedAt: null,
  readingMinutes: 3,
  createdAt: new Date(),
  updatedAt: new Date(),
};

const withNote = { ...link, notes: [{ id: 'n', text: 'Onthouden', createdAt: new Date().toISOString() }] };

beforeEach(() => {
  localStorage.clear();
  vi.stubGlobal(
    'fetch',
    vi.fn(async (_url: string, init?: RequestInit) => ({
      ok: true,
      json: async () => (init?.method === 'POST' ? withNote : { html: '<p>Tekst</p>' }),
    })),
  );
});

afterEach(() => {
  vi.unstubAllGlobals();
});

async function addNote() {
  const user = userEvent.setup();
  await user.click(screen.getByRole('button', { name: 'Notitie toevoegen' }));
  await user.type(screen.getByRole('textbox', { name: 'Notitie' }), 'Onthouden');
  await user.click(screen.getByRole('button', { name: 'Bewaar' }));
  await screen.findByText('Onthouden');
}

test('shows the title, category and tags', () => {
  render(<EmbeddedReader link={link} />);
  expect(screen.getByRole('heading', { name: 'Artikel A' })).toBeInTheDocument();
  expect(screen.getByText('Tech')).toBeInTheDocument();
  expect(screen.getByText('swift')).toBeInTheDocument();
  expect(screen.queryByRole('button', { name: 'Terug' })).not.toBeInTheDocument();
});

test('tells the app when the item changed', async () => {
  const postMessage = vi.fn();
  vi.stubGlobal('webkit', { messageHandlers: { instavol: { postMessage } } });
  render(<EmbeddedReader link={link} />);
  await addNote();
  await waitFor(() => expect(postMessage).toHaveBeenCalledWith({ type: 'changed' }));
});

test('also works outside the app', async () => {
  render(<EmbeddedReader link={link} />);
  await addNote();
});

test('tells the app when the session has ended', async () => {
  const postMessage = vi.fn();
  vi.stubGlobal('webkit', { messageHandlers: { instavol: { postMessage } } });
  vi.stubGlobal(
    'fetch',
    vi.fn(async (_url: string, init?: RequestInit) =>
      init?.method === 'POST'
        ? { ok: false, status: 401, json: async () => ({}) }
        : { ok: true, status: 200, json: async () => ({ html: '<p>Tekst</p>' }) },
    ),
  );
  const user = userEvent.setup();
  render(<EmbeddedReader link={link} />);
  await user.click(screen.getByRole('button', { name: 'Notitie toevoegen' }));
  await user.type(screen.getByRole('textbox', { name: 'Notitie' }), 'Onthouden');
  await user.click(screen.getByRole('button', { name: 'Bewaar' }));
  await waitFor(() => expect(postMessage).toHaveBeenCalledWith({ type: 'unauthorized' }));
});

test('tells the app which reading settings were chosen', async () => {
  const postMessage = vi.fn();
  vi.stubGlobal('webkit', { messageHandlers: { instavol: { postMessage } } });
  render(<EmbeddedReader link={link} />);
  await userEvent.click(screen.getByRole('button', { name: 'Weergave' }));
  await userEvent.click(screen.getByRole('radio', { name: 'Zonder' }));
  expect(postMessage).toHaveBeenCalledWith({ type: 'settings', settings: expect.objectContaining({ font: 'sans' }) });
  localStorage.clear();
});

test('tells the app when a photo fills the screen', async () => {
  const postMessage = vi.fn();
  vi.stubGlobal('webkit', { messageHandlers: { instavol: { postMessage } } });
  render(<EmbeddedReader link={{ ...link, kind: 'image', url: null, imageUrl: '/p/1', photoUrls: ['/p/1', '/p/2'] }} />);
  await userEvent.click(screen.getByRole('button', { name: /^Foto 2 van 2/ }));
  expect(postMessage).toHaveBeenLastCalledWith({ type: 'fullscreen', open: true });
  await userEvent.click(screen.getByRole('button', { name: 'Sluiten' }));
  expect(postMessage).toHaveBeenLastCalledWith({ type: 'fullscreen', open: false });
});
