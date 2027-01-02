// @vitest-environment jsdom
import '@testing-library/jest-dom/vitest';
import { act, fireEvent, render, screen, waitFor } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import Reader from '@/app/components/Reader';
import { loadSettings, saveSettings, sizeSteps } from '@/app/components/ReaderSettings';
import type { LinkRow } from '@/lib/schema';

const link: LinkRow = {
  id: '1',
  userId: 'user-a',
  kind: 'link',
  url: 'https://a.example',
  title: 'Artikel A',
  status: 'done',
  summary: 'Samenvatting A',
  category: null,
  errorMessage: null,
  tags: [],
  notes: [],
  highlights: [],
  imageUrl: null,
  photoUrls: [],
  byline: null,
  publishedAt: null,
  readingMinutes: null,
  createdAt: new Date(),
  updatedAt: new Date(),
};

beforeEach(() => {
  localStorage.clear();
  vi.stubGlobal('fetch', vi.fn().mockResolvedValue({ ok: true, json: async () => ({ html: '<p>Tekst</p>' }) }));
});

function renderReader(onClose = vi.fn()) {
  render(<Reader link={link} domain="a.example" actions={null} onClose={onClose} />);
  return screen.getByRole('dialog', { name: 'Artikel A' });
}

test('settings change the reader right away and are remembered on this device', async () => {
  const user = userEvent.setup();
  const reader = renderReader();
  expect(reader).toHaveAttribute('data-font', 'serif');

  await user.click(screen.getByRole('button', { name: 'Weergave' }));
  await user.click(screen.getByRole('radio', { name: 'Zonder' }));
  await user.click(screen.getByRole('radio', { name: 'Sepia' }));
  await user.click(screen.getByRole('switch', { name: 'Vettere tekst' }));

  expect(reader).toHaveAttribute('data-font', 'sans');
  expect(reader).toHaveAttribute('data-theme', 'sepia');
  expect(reader).toHaveAttribute('data-bold', 'true');
  expect(loadSettings()).toMatchObject({ font: 'sans', theme: 'sepia', bold: true });

  await user.click(screen.getByRole('button', { name: 'Standaard herstellen' }));
  expect(reader).toHaveAttribute('data-font', 'serif');
  expect(loadSettings().theme).toBe('auto');
});

test("shows the card's image next to the title, only when there is one", () => {
  const { container, rerender } = render(<Reader link={link} domain="a.example" actions={null} onClose={vi.fn()} />);
  expect(container.querySelector('img')).toBeNull();

  rerender(
    <Reader link={{ ...link, imageUrl: 'https://a.example/x.jpg' }} domain="a.example" actions={null} onClose={vi.fn()} />,
  );
  expect(container.querySelector('img')).toHaveAttribute('src', 'https://a.example/x.jpg');
});

test('Escape closes the settings first, then the reader', async () => {
  const user = userEvent.setup();
  const onClose = vi.fn();
  renderReader(onClose);

  await user.click(screen.getByRole('button', { name: 'Weergave' }));
  await user.keyboard('{Escape}');
  expect(screen.queryByRole('dialog', { name: 'Weergave' })).not.toBeInTheDocument();
  expect(onClose).not.toHaveBeenCalled();

  await user.keyboard('{Escape}');
  expect(onClose).toHaveBeenCalled();
});

test('a recipe shows only the recipe, without summary or reading time', async () => {
  vi.stubGlobal(
    'fetch',
    vi.fn().mockResolvedValue({ ok: true, json: async () => ({ html: '<div data-recipe=""><h2>Ingrediënten</h2></div>', recipe: true }) }),
  );
  render(<Reader link={{ ...link, readingMinutes: 3 }} domain="a.example" actions={null} onClose={vi.fn()} />);
  expect(await screen.findByText('Ingrediënten')).toBeInTheDocument();
  expect(screen.queryByText('Samenvatting A')).not.toBeInTheDocument();
  expect(screen.queryByText(/leestijd/)).not.toBeInTheDocument();
});

test('an article shows no AI summary above its text', async () => {
  renderReader();
  await waitFor(() => expect(screen.queryByText('Artikel laden...')).not.toBeInTheDocument());
  expect(screen.queryByText('Samenvatting A')).not.toBeInTheDocument();
});

test('unreadable saved settings fall back to the defaults', () => {
  localStorage.setItem('instavol.reader', JSON.stringify({ font: 'comic', size: 99, bold: 'ja' }));
  expect(loadSettings()).toMatchObject({ font: 'serif', size: 2, bold: false });
});

test('a recipe shows its ingredients as one table, with a row for each group', async () => {
  vi.stubGlobal(
    'fetch',
    vi.fn().mockResolvedValue({
      ok: true,
      json: async () => ({
        html: '<div data-recipe=""><h2>Ingrediënten</h2><ul><li>200 g bloem</li></ul><h3>Saus</h3><ul><li>zout</li></ul><h2>Bereiding</h2><ol><li>Mengen</li></ol></div>',
        recipe: true,
      }),
    }),
  );
  render(<Reader link={{ ...link, readingMinutes: 3 }} domain="a.example" actions={null} onClose={vi.fn()} />);
  const table = await screen.findByRole('table');
  expect(screen.getByRole('columnheader', { name: 'Hoeveelheid' })).toBeInTheDocument();
  const rows = Array.from(table.querySelectorAll('tbody tr')).map((row) =>
    Array.from(row.children).map((cell) => cell.textContent),
  );
  expect(rows).toEqual([['200 g', 'bloem'], ['Saus'], ['', 'zout']]);
  expect(screen.getByText('Mengen')).toBeInTheDocument();
});

test('a note can be added from the reader and is shown above the article', async () => {
  const user = userEvent.setup();
  const note = { id: 'n1', text: 'Minder zout', createdAt: '2026-11-01T12:00:00.000Z' };
  const fetchMock = vi.fn(async (url: string) => ({
    ok: true,
    json: async () => (url.endsWith('/notes') ? { ...link, notes: [note] } : { html: '<p>Tekst</p>' }),
  }));
  vi.stubGlobal('fetch', fetchMock);
  const onChange = vi.fn();
  const { rerender } = render(<Reader link={link} domain="a.example" actions={null} onChange={onChange} onClose={vi.fn()} />);

  await user.click(screen.getByRole('button', { name: 'Notitie toevoegen' }));
  await user.type(screen.getByRole('textbox', { name: 'Notitie' }), 'Minder zout');
  await user.click(screen.getByRole('button', { name: 'Bewaar' }));

  expect(fetchMock).toHaveBeenCalledWith('/api/links/1/notes', expect.objectContaining({ method: 'POST' }));
  expect(onChange).toHaveBeenCalledWith(expect.objectContaining({ notes: [note] }));
  expect(screen.queryByRole('dialog', { name: 'Notitie' })).not.toBeInTheDocument();

  rerender(<Reader link={{ ...link, notes: [note] }} domain="a.example" actions={null} onChange={onChange} onClose={vi.fn()} />);
  expect(screen.getByRole('region', { name: 'Notitie' })).toHaveTextContent('Minder zout');
});

test('a note of more than 7 sentences is cut off behind "Lees meer"', async () => {
  const user = userEvent.setup();
  const text = Array.from({ length: 9 }, (_, i) => `Zin ${i + 1}.`).join(' ');
  const short = { id: 'n2', text: 'Kort. Heel kort.', createdAt: '2026-11-01T12:00:00.000Z' };
  const long = { id: 'n1', text, createdAt: '2026-11-01T12:00:00.000Z' };
  const scrollIntoView = vi.fn();
  Element.prototype.scrollIntoView = scrollIntoView;
  render(<Reader link={{ ...link, notes: [short, long] }} domain="a.example" actions={null} onClose={vi.fn()} />);

  const region = screen.getByRole('region', { name: /Notities/ });
  expect(region).toHaveTextContent('Zin 7.…');
  expect(region).not.toHaveTextContent('Zin 8.');
  // Only the long note gets the button.
  expect(screen.getAllByRole('button', { name: 'Lees meer' })).toHaveLength(1);

  await user.click(screen.getByRole('button', { name: 'Lees meer' }));
  expect(region).toHaveTextContent('Zin 9.');
  expect(scrollIntoView).not.toHaveBeenCalled();
  await user.click(screen.getByRole('button', { name: 'Minder' }));
  // Back at the start of that note.
  expect(scrollIntoView).toHaveBeenCalledTimes(1);
  expect(scrollIntoView.mock.contexts[0]).toHaveTextContent('Zin 1.');
  // 'nearest' would do nothing for a note taller than the screen.
  expect(scrollIntoView).toHaveBeenCalledWith(expect.objectContaining({ block: 'start' }));
  expect(region).not.toHaveTextContent('Zin 8.');
});

describe('highlighting text', () => {
  afterEach(() => {
    document.getSelection()?.removeAllRanges();
  });

  function select(node: Node) {
    const range = document.createRange();
    range.selectNodeContents(node);
    const selection = document.getSelection()!;
    selection.removeAllRanges();
    selection.addRange(range);
    act(() => {
      document.dispatchEvent(new Event('selectionchange'));
    });
  }

  test('"Highlight" saves the selection, and a tap on the marked text offers to remove it', async () => {
    const withHighlight = {
      ...link,
      highlights: [{ id: 'h1', text: 'Tekst', prefix: '', suffix: '', createdAt: '2026-11-04T10:00:00.000Z' }],
    };
    const fetchMock = vi.fn((url: string, init?: RequestInit) => {
      if (init?.method === 'POST') return Promise.resolve({ ok: true, json: async () => withHighlight });
      if (init?.method === 'DELETE') return Promise.resolve({ ok: true, json: async () => ({ ...link, highlights: [] }) });
      return Promise.resolve({ ok: true, json: async () => ({ html: '<p>Tekst</p>' }) });
    });
    vi.stubGlobal('fetch', fetchMock);
    const onChange = vi.fn();
    const { rerender } = render(<Reader link={link} domain="a.example" actions={null} onChange={onChange} onClose={vi.fn()} />);

    select(await screen.findByText('Tekst'));
    await userEvent.click(screen.getByRole('button', { name: 'Highlight' }));
    expect(fetchMock).toHaveBeenCalledWith(
      '/api/links/1/highlights',
      expect.objectContaining({ method: 'POST', body: JSON.stringify({ text: 'Tekst', prefix: '', suffix: '', replaces: [] }) }),
    );
    expect(onChange).toHaveBeenCalledWith(withHighlight);

    rerender(<Reader link={withHighlight} domain="a.example" actions={null} onChange={onChange} onClose={vi.fn()} />);
    const mark = document.querySelector('mark[data-highlight-id="h1"]')!;
    expect(mark).toHaveTextContent('Tekst');
    await userEvent.click(mark);
    await userEvent.click(screen.getByRole('button', { name: 'Highlight weg' }));
    expect(fetchMock).toHaveBeenCalledWith('/api/links/1/highlights/h1', expect.objectContaining({ method: 'DELETE' }));
  });

  test('selecting article text shows only a Highlight button; a selection outside the body shows nothing', async () => {
    renderReader();
    select(await screen.findByText('Tekst'));
    expect(screen.getByRole('button', { name: 'Highlight' })).toBeInTheDocument();
    expect(screen.queryByRole('button', { name: 'Onderzoek' })).not.toBeInTheDocument();
    select(screen.getByRole('heading', { name: 'Artikel A' }));
    await new Promise((resolve) => setTimeout(resolve, 350));
    expect(screen.queryByRole('button', { name: 'Highlight' })).not.toBeInTheDocument();
  });

  test('selecting text that is already highlighted offers to remove it instead of highlighting it again', async () => {
    const withHighlight = {
      ...link,
      highlights: [{ id: 'h1', text: 'Tekst', prefix: '', suffix: '', createdAt: '2026-11-04T10:00:00.000Z' }],
    };
    render(<Reader link={withHighlight} domain="a.example" actions={null} onClose={vi.fn()} />);
    await screen.findByText('Tekst');
    select(document.querySelector('mark[data-highlight-id="h1"]')!);
    expect(screen.getByRole('button', { name: 'Highlight weg' })).toBeInTheDocument();
    expect(screen.queryByRole('button', { name: 'Highlight' })).not.toBeInTheDocument();
  });
});

describe('swiping back in the home-screen app', () => {
  let now = 0;

  beforeEach(() => {
    Object.defineProperty(navigator, 'standalone', { value: true, configurable: true });
    // Every reading of the clock is 50 ms later: a calm, steady swipe.
    now = 0;
    vi.spyOn(Date, 'now').mockImplementation(() => (now += 50));
  });

  afterEach(() => {
    Reflect.deleteProperty(navigator, 'standalone');
    vi.mocked(Date.now).mockRestore();
  });

  function drag(reader: HTMLElement, points: [number, number][]) {
    fireEvent.touchStart(reader, { touches: [{ clientX: points[0][0], clientY: points[0][1] }] });
    for (const [x, y] of points.slice(1)) fireEvent.touchMove(reader, { touches: [{ clientX: x, clientY: y }] });
    const [x, y] = points[points.length - 1];
    fireEvent.touchEnd(reader, { changedTouches: [{ clientX: x, clientY: y }] });
  }

  test('the reader follows the finger, the overview follows it, and past half way it slides away and closes', async () => {
    const onClose = vi.fn();
    const onSwipe = vi.fn();
    render(<Reader link={link} domain="a.example" actions={null} onClose={onClose} onSwipe={onSwipe} />);
    const reader = screen.getByRole('dialog', { name: 'Artikel A' });
    fireEvent.touchStart(reader, { touches: [{ clientX: 60, clientY: 100 }] });
    fireEvent.touchMove(reader, { touches: [{ clientX: 160, clientY: 105 }] });
    expect(reader.style.transform).toBe('translateX(100px)');
    expect(onSwipe).toHaveBeenLastCalledWith(100 / window.innerWidth, 'none');
    fireEvent.touchMove(reader, { touches: [{ clientX: 700, clientY: 105 }] });
    fireEvent.touchEnd(reader, { changedTouches: [{ clientX: 700, clientY: 105 }] });
    expect(reader.style.transform).toBe(`translateX(${window.innerWidth}px)`);
    await vi.waitFor(() => expect(onClose).toHaveBeenCalled());
    expect(onSwipe).toHaveBeenLastCalledWith(null, 'none');
  });

  test('a short, slow drag springs back without closing', async () => {
    const onClose = vi.fn();
    const reader = renderReader(onClose);
    drag(reader, [[60, 100], [80, 100], [100, 100], [110, 100]]);
    expect(reader.style.transform).toBe('');
    await new Promise((resolve) => setTimeout(resolve, 400));
    expect(onClose).not.toHaveBeenCalled();
  });

  test('a quick flick closes it even when it is short', async () => {
    const onClose = vi.fn();
    const reader = renderReader(onClose);
    now = 0;
    vi.mocked(Date.now).mockImplementation(() => (now += 10));
    drag(reader, [[60, 100], [90, 100], [140, 100], [200, 100]]);
    await vi.waitFor(() => expect(onClose).toHaveBeenCalled());
  });

  test('scrolling down is not a swipe', () => {
    const reader = renderReader();
    drag(reader, [[60, 100], [62, 140], [70, 400]]);
    expect(reader.style.transform).toBe('');
  });
});

test('in Safari a swipe from the left edge is left to Safari itself', () => {
  const reader = renderReader();
  fireEvent.touchStart(reader, { touches: [{ clientX: 5, clientY: 100 }] });
  fireEvent.touchMove(reader, { touches: [{ clientX: 100, clientY: 100 }] });
  fireEvent.touchMove(reader, { touches: [{ clientX: 250, clientY: 100 }] });
  expect(reader.style.transform).toBe('');
});

test('in Safari a swipe that starts further in drags the reader too', () => {
  const reader = renderReader();
  fireEvent.touchStart(reader, { touches: [{ clientX: 80, clientY: 100 }] });
  fireEvent.touchMove(reader, { touches: [{ clientX: 100, clientY: 100 }] });
  fireEvent.touchMove(reader, { touches: [{ clientX: 250, clientY: 100 }] });
  expect(reader.style.transform).toBe('translateX(170px)');
});
test('scrolling down hides the top bar, scrolling up brings it back', async () => {
  const reader = renderReader();
  const bar = screen.getByRole('button', { name: 'Terug' }).parentElement!;
  const scrollTo = (y: number) => {
    reader.scrollTop = y;
    act(() => {
      reader.dispatchEvent(new Event('scroll'));
    });
  };
  scrollTo(300);
  await vi.waitFor(() => expect(bar).toHaveAttribute('data-hidden'));
  scrollTo(280);
  await vi.waitFor(() => expect(bar).not.toHaveAttribute('data-hidden'));
  scrollTo(500);
  await vi.waitFor(() => expect(bar).toHaveAttribute('data-hidden'));
  scrollTo(20);
  await vi.waitFor(() => expect(bar).not.toHaveAttribute('data-hidden'));
});

test('a link in a note under an article can be clicked', () => {
  const note = { id: 'n1', text: 'Bron: https://b.example/x', createdAt: '2026-11-01T12:00:00.000Z' };
  render(<Reader link={{ ...link, notes: [note] }} domain="a.example" actions={null} onClose={vi.fn()} />);
  const anchor = screen.getByRole('region', { name: 'Notitie' }).querySelector('a');
  expect(anchor).toHaveAttribute('href', 'https://b.example/x');
  expect(anchor).toHaveAttribute('target', '_blank');
});

test('embedded in the app: no back button of its own', () => {
  render(<Reader link={link} domain="a.example" actions={null} onClose={vi.fn()} embedded />);
  expect(screen.queryByRole('button', { name: 'Terug' })).not.toBeInTheDocument();
  expect(screen.getByRole('button', { name: 'Weergave' })).toBeInTheDocument();
  expect(screen.getByRole('button', { name: 'Notitie toevoegen' })).toBeInTheDocument();
});

test('embedded in the app: a swipe does not drag the reader', () => {
  render(<Reader link={link} domain="a.example" actions={null} onClose={vi.fn()} embedded />);
  const reader = screen.getByRole('dialog', { name: 'Artikel A' });
  fireEvent.touchStart(reader, { touches: [{ clientX: 100, clientY: 100 }] });
  fireEvent.touchMove(reader, { touches: [{ clientX: 300, clientY: 100 }] });
  expect(reader.style.transform).toBe('');
});

test('the picture sits right under the title', () => {
  const { container } = render(<Reader link={{ ...link, imageUrl: 'https://a.example/p.jpg' }} domain="a.example" actions={null} onClose={vi.fn()} />);
  expect(screen.getByRole('heading', { level: 1 }).nextElementSibling).toBe(container.querySelector('img'));
});

test('the text size goes in small steps, and a size chosen before stays the same', () => {
  expect(sizeSteps.every((step, i) => i === 0 || step - sizeSteps[i - 1] <= 0.13)).toBe(true);
  // Saved by the earlier version: the third of seven steps, which was 115%.
  localStorage.setItem('instavol.reader', JSON.stringify({ size: 2 }));
  expect(sizeSteps[loadSettings().size]).toBe(1.15);
  saveSettings({ ...loadSettings(), size: sizeSteps.indexOf(1.3) });
  expect(sizeSteps[loadSettings().size]).toBe(1.3);
  localStorage.clear();
});

describe('a collage', () => {
  const collage: LinkRow = { ...link, kind: 'image', url: null, title: 'Uitje', imageUrl: '/p/1', photoUrls: ['/p/1', '/p/2', '/p/3'] };

  test('shows all photos below each other, and a tap opens that one fullscreen', async () => {
    const onClose = vi.fn();
    render(<Reader link={collage} domain="" actions={null} onClose={onClose} />);
    for (const number of [1, 2, 3]) {
      const button = screen.getByRole('button', { name: `Foto ${number} van 3 op volledig scherm bekijken` });
      expect(button.querySelector('img')).toHaveAttribute('src', `/p/${number}`);
    }
    await userEvent.click(screen.getByRole('button', { name: 'Foto 2 van 3 op volledig scherm bekijken' }));
    expect(screen.getByText('2 / 3')).toBeInTheDocument();
    await userEvent.keyboard('{Escape}');
    expect(screen.queryByText('2 / 3')).not.toBeInTheDocument();
    expect(onClose).not.toHaveBeenCalled();
  });

  test('tells when a photo is open, also when the reader goes away', async () => {
    const onFullscreen = vi.fn();
    const { unmount } = render(<Reader link={collage} domain="" actions={null} onClose={vi.fn()} onFullscreen={onFullscreen} />);
    expect(onFullscreen).not.toHaveBeenCalled();
    await userEvent.click(screen.getByRole('button', { name: /^Foto 1 van 3/ }));
    await userEvent.keyboard('{ArrowRight}{Escape}');
    expect(onFullscreen.mock.calls).toEqual([[true], [false]]);
    await userEvent.click(screen.getByRole('button', { name: /^Foto 1 van 3/ }));
    unmount();
    expect(onFullscreen).toHaveBeenLastCalledWith(false);
  });
});
