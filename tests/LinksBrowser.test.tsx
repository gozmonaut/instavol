// @vitest-environment jsdom
import '@testing-library/jest-dom/vitest';
import { act, fireEvent, render, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import LinksBrowser from '@/app/components/LinksBrowser';
import type { LinkRow } from '@/lib/schema';

const routerReplace = vi.fn();
vi.mock('next/navigation', () => ({ useRouter: () => ({ replace: routerReplace }) }));
const signOut = vi.hoisted(() => vi.fn());
const changePassword = vi.hoisted(() => vi.fn());
vi.mock('@/lib/auth/client', () => ({ authClient: { signOut, changePassword } }));

const fixture: LinkRow[] = [
  {
    id: '1',
    userId: 'user-a',
    kind: 'link',
    url: 'https://a.example',
    title: 'Artikel A',
    status: 'done',
    summary: 'Samenvatting A',
    category: 'Tech',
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
  },
  {
    id: '2',
    userId: 'user-a',
    kind: 'link',
    url: 'https://b.example',
    title: 'Artikel B',
    status: 'failed',
    summary: null,
    category: null,
    errorMessage: 'Kon pagina niet ophalen',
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
  },
];

// Card and reader actions sit behind the "..." button; the menu is a dropdown under the button.
async function chooseAction(name: string, opener: HTMLElement) {
  await userEvent.click(opener);
  const menu = screen.getByRole('menu');
  await userEvent.click(within(menu).getByRole('menuitem', { name }));
}

function moreButton(index = 0) {
  return screen.getAllByRole('button', { name: 'Meer' })[index];
}

test('renders links, and only offers retry for non-done items', async () => {
  render(<LinksBrowser initialLinks={fixture} />);
  expect(screen.getByText('Artikel A')).toBeInTheDocument();
  expect(screen.getByText('Samenvatting A')).toBeInTheDocument();
  await userEvent.click(moreButton(0));
  expect(screen.queryByRole('menuitem', { name: 'Opnieuw verwerken' })).not.toBeInTheDocument();
  await userEvent.keyboard('{Escape}');
  expect(screen.queryByRole('menu')).not.toBeInTheDocument();
  await userEvent.click(moreButton(1));
  expect(screen.getByRole('menuitem', { name: 'Opnieuw verwerken' })).toBeInTheDocument();
});

test('typing in search fetches /api/links?q=... and replaces the list', async () => {
  const fetchMock = vi.fn().mockResolvedValue({ json: async () => ({ links: [fixture[0]] }) });
  vi.stubGlobal('fetch', fetchMock);
  render(<LinksBrowser initialLinks={fixture} />);
  await userEvent.type(screen.getByRole('searchbox'), 'Artikel A');
  await waitFor(() => expect(fetchMock).toHaveBeenCalledWith(expect.stringContaining('q=Artikel')));
});

test('selecting a category fetches /api/links?category=...', async () => {
  const fetchMock = vi.fn().mockResolvedValue({ json: async () => ({ links: [fixture[0]] }) });
  vi.stubGlobal('fetch', fetchMock);
  render(<LinksBrowser initialLinks={fixture} />);
  await userEvent.selectOptions(screen.getByRole('combobox'), 'Tech');
  await waitFor(() => expect(fetchMock).toHaveBeenCalledWith(expect.stringContaining('category=Tech')));
});

describe('the category label on a card', () => {
  test('tapping it filters on that category straight away, tapping it again shows everything', async () => {
    const fetchMock = vi.fn().mockResolvedValue({ json: async () => ({ links: [fixture[0]] }) });
    vi.stubGlobal('fetch', fetchMock);
    render(<LinksBrowser initialLinks={fixture} />);
    await userEvent.click(screen.getByRole('button', { name: 'Categorie Tech' }));
    expect(screen.queryByRole('dialog')).not.toBeInTheDocument();
    expect(screen.getByRole('combobox')).toHaveValue('Tech');
    await waitFor(() => expect(fetchMock).toHaveBeenCalledWith(expect.stringContaining('category=Tech')));
    await userEvent.click(screen.getByRole('button', { name: 'Categorie Tech' }));
    expect(screen.getByRole('combobox')).toHaveValue('');
  });

  test('"Categorie wijzigen" is also in the "..." menu', async () => {
    const fetchMock = vi.fn((url: string, init?: RequestInit) =>
      Promise.resolve(
        url === '/api/categories'
          ? { ok: true, json: async () => ({ categories: ['Tech', 'Koken'] }) }
          : { ok: true, json: async () => ({ ...fixture[0], category: JSON.parse(String(init?.body)).category }) },
      ),
    );
    vi.stubGlobal('fetch', fetchMock);
    render(<LinksBrowser initialLinks={fixture} />);
    await chooseAction('Categorie wijzigen', moreButton(0));
    expect(await screen.findByRole('button', { name: 'Tech' })).toHaveAttribute('aria-pressed', 'true');
    await userEvent.click(screen.getByRole('button', { name: 'Koken' }));
    expect(fetchMock).toHaveBeenCalledWith('/api/links/1', expect.objectContaining({ body: JSON.stringify({ category: 'Koken' }) }));
    expect(await screen.findByRole('button', { name: 'Categorie Koken' })).toBeInTheDocument();
  });

  test('a new category can be typed and saved with Enter', async () => {
    const fetchMock = vi.fn((url: string, init?: RequestInit) =>
      Promise.resolve(
        url === '/api/categories'
          ? { ok: true, json: async () => ({ categories: ['Tech'] }) }
          : { ok: true, json: async () => ({ ...fixture[0], category: JSON.parse(String(init?.body)).category }) },
      ),
    );
    vi.stubGlobal('fetch', fetchMock);
    render(<LinksBrowser initialLinks={fixture} />);
    await chooseAction('Categorie wijzigen', moreButton(0));
    const input = await screen.findByLabelText('Nieuwe categorie');
    expect(input).toHaveValue('Tech');
    await userEvent.clear(input);
    await userEvent.type(input, 'Wetenschap{Enter}');
    expect(fetchMock).toHaveBeenCalledWith(
      '/api/links/1',
      expect.objectContaining({ method: 'PATCH', body: JSON.stringify({ category: 'Wetenschap' }) }),
    );
    expect(await screen.findByRole('button', { name: 'Categorie Wetenschap' })).toBeInTheDocument();
  });
});

describe('browser back button in the reader', () => {
  const article = { ...fixture[0], readingMinutes: 2 };

  beforeEach(() => {
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue({ ok: true, json: async () => ({ html: '<p>Tekst</p>' }) }));
  });

  test('opening the reader adds a history entry, and back closes the reader', async () => {
    const push = vi.spyOn(window.history, 'pushState');
    render(<LinksBrowser initialLinks={[article]} />);
    await userEvent.click(screen.getByRole('link', { name: article.title! }));
    expect(screen.getByRole('dialog', { name: article.title! })).toBeInTheDocument();
    expect(push).toHaveBeenCalledTimes(1);

    act(() => {
      window.dispatchEvent(new PopStateEvent('popstate'));
    });
    expect(screen.queryByRole('dialog')).not.toBeInTheDocument();
  });

  test('closing with the back arrow removes the extra history entry again', async () => {
    const back = vi.spyOn(window.history, 'back').mockImplementation(() => {});
    render(<LinksBrowser initialLinks={[article]} />);
    await userEvent.click(screen.getByRole('link', { name: article.title! }));
    await userEvent.click(screen.getByRole('button', { name: 'Terug' }));
    await waitFor(() => expect(back).toHaveBeenCalledTimes(1));
  });
});

test('only items without a reader view show the external link icon before the title', () => {
  const { container } = render(<LinksBrowser initialLinks={[fixture[0], { ...fixture[1], readingMinutes: 3 }]} />);
  expect(container.querySelectorAll('svg[class*="externalIcon"]')).toHaveLength(1);
  expect(screen.getByRole('link', { name: fixture[0].title! }).querySelector('svg')).not.toBeNull();
  expect(screen.getByRole('link', { name: fixture[1].title! }).querySelector('svg')).toBeNull();
});

describe('light and dark mode button', () => {
  afterEach(() => {
    delete document.documentElement.dataset.theme;
    localStorage.removeItem('instavol-theme');
  });

  test('switches the theme on <html> and remembers it', async () => {
    render(<LinksBrowser initialLinks={fixture} />);
    const button = screen.getByRole('button', { name: 'Wissel tussen licht en donker' });
    document.documentElement.dataset.theme = 'light';
    await userEvent.click(button);
    expect(document.documentElement.dataset.theme).toBe('dark');
    expect(localStorage.getItem('instavol-theme')).toBe('dark');
    await userEvent.click(button);
    expect(document.documentElement.dataset.theme).toBe('light');
    expect(localStorage.getItem('instavol-theme')).toBe('light');
  });
});

test('a tap outside the open "..." menu only closes it, without opening the card underneath', async () => {
  vi.stubGlobal('fetch', vi.fn().mockResolvedValue({ ok: true, json: async () => ({ html: '<p>Tekst</p>' }) }));
  const article = { ...fixture[0], readingMinutes: 3 };
  render(<LinksBrowser initialLinks={[article, fixture[1]]} />);
  await userEvent.click(moreButton(1));
  expect(screen.getByRole('menu')).toBeInTheDocument();
  await userEvent.click(screen.getByRole('link', { name: article.title! }));
  expect(screen.queryByRole('menu')).not.toBeInTheDocument();
  expect(screen.queryByRole('dialog')).not.toBeInTheDocument();
  // The next tap works normally again.
  await userEvent.click(screen.getByRole('link', { name: article.title! }));
  expect(screen.getByRole('dialog', { name: article.title! })).toBeInTheDocument();
});

describe('the "..." menu and scrolling', () => {
  afterEach(() => {
    Object.defineProperty(window, 'scrollY', { value: 0, configurable: true });
  });

  test('rubber-banding at the top of the page (scroll events at scrollY 0) keeps the menu open', async () => {
    render(<LinksBrowser initialLinks={fixture} />);
    await userEvent.click(moreButton(0));
    act(() => {
      document.dispatchEvent(new Event('scroll'));
      window.dispatchEvent(new Event('scroll'));
    });
    expect(screen.getByRole('menu')).toBeInTheDocument();
  });

  test('really scrolling the page closes the menu', async () => {
    render(<LinksBrowser initialLinks={fixture} />);
    await userEvent.click(moreButton(0));
    Object.defineProperty(window, 'scrollY', { value: 120, configurable: true });
    act(() => {
      document.dispatchEvent(new Event('scroll', { bubbles: true }));
    });
    expect(screen.queryByRole('menu')).not.toBeInTheDocument();
  });
});

describe('top bar on scroll', () => {
  function scrollTo(y: number) {
    Object.defineProperty(window, 'scrollY', { value: y, configurable: true });
    act(() => {
      window.dispatchEvent(new Event('scroll'));
    });
  }

  afterEach(() => {
    Object.defineProperty(window, 'scrollY', { value: 0, configurable: true });
  });

  const level = () => screen.getByRole('main').getAttribute('data-header-level');

  test('scrolling down hides logo bar and search bar; scrolling up brings both back at once', async () => {
    render(<LinksBrowser initialLinks={fixture} />);
    scrollTo(400);
    await waitFor(() => expect(level()).toBe('0'));
    scrollTo(380);
    await waitFor(() => expect(level()).toBe('2'));
    scrollTo(600);
    await waitFor(() => expect(level()).toBe('0'));
    scrollTo(560);
    await waitFor(() => expect(level()).toBe('2'));
  });

  test('at the very top the page looks as at the top', async () => {
    render(<LinksBrowser initialLinks={fixture} />);
    scrollTo(500);
    await waitFor(() => expect(level()).toBe('0'));
    scrollTo(300);
    await waitFor(() => expect(level()).toBe('2'));
    scrollTo(0);
    await waitFor(() => expect(level()).toBe('1'));
  });

  test('scrolling down near the top does not hide it yet, and a tiny movement changes nothing', async () => {
    render(<LinksBrowser initialLinks={fixture} />);
    scrollTo(80);
    await new Promise((resolve) => setTimeout(resolve, 50));
    expect(level()).toBe('1');
    scrollTo(300);
    await waitFor(() => expect(level()).toBe('0'));
    scrollTo(296);
    await new Promise((resolve) => setTimeout(resolve, 50));
    expect(level()).toBe('0');
  });
});

describe('opening the app again', () => {
  let now = 0;
  const newItem = { ...fixture[0], id: '99', title: 'Net bewaard artikel' };

  function setVisibility(state: 'hidden' | 'visible') {
    Object.defineProperty(document, 'visibilityState', { value: state, configurable: true });
    act(() => {
      document.dispatchEvent(new Event('visibilitychange'));
    });
  }

  beforeEach(() => {
    now = 1000;
    vi.spyOn(Date, 'now').mockImplementation(() => now);
  });

  afterEach(() => {
    vi.mocked(Date.now).mockRestore();
    Reflect.deleteProperty(document, 'visibilityState');
  });

  test('after being away a while, the newly saved items are fetched with the current filters', async () => {
    const fetchMock = vi.fn().mockResolvedValue({ json: async () => ({ links: [newItem, ...fixture] }) });
    vi.stubGlobal('fetch', fetchMock);
    render(<LinksBrowser initialLinks={fixture} />);
    expect(screen.queryByText('Net bewaard artikel')).not.toBeInTheDocument();
    setVisibility('hidden');
    now += 60_000;
    setVisibility('visible');
    expect(await screen.findByText('Net bewaard artikel')).toBeInTheDocument();
    expect(fetchMock).toHaveBeenCalledWith('/api/links?', expect.objectContaining({ cache: 'no-store' }));
  });

  test('switching apps for a moment does not reload anything', async () => {
    const fetchMock = vi.fn().mockResolvedValue({ json: async () => ({ links: [newItem] }) });
    vi.stubGlobal('fetch', fetchMock);
    render(<LinksBrowser initialLinks={fixture} />);
    setVisibility('hidden');
    now += 3_000;
    setVisibility('visible');
    await new Promise((resolve) => setTimeout(resolve, 30));
    expect(fetchMock).not.toHaveBeenCalled();
  });
});

describe('clearing the search term', () => {
  test('the cross shows only with text, and clears it and keeps focus in the field', async () => {
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue({ json: async () => ({ links: fixture }) }));
    render(<LinksBrowser initialLinks={fixture} />);
    expect(screen.queryByRole('button', { name: 'Zoekterm wissen' })).not.toBeInTheDocument();
    const field = screen.getByRole('searchbox');
    await userEvent.type(field, 'romeinen');
    await userEvent.click(screen.getByRole('button', { name: 'Zoekterm wissen' }));
    expect(field).toHaveValue('');
    expect(field).toHaveFocus();
    expect(screen.queryByRole('button', { name: 'Zoekterm wissen' })).not.toBeInTheDocument();
  });
});

test('clicking the logo clears the search and filters', async () => {
  const fetchMock = vi.fn().mockResolvedValue({ json: async () => ({ links: fixture }) });
  vi.stubGlobal('fetch', fetchMock);
  window.scrollTo = vi.fn();
  render(<LinksBrowser initialLinks={fixture} />);
  await userEvent.type(screen.getByRole('searchbox'), 'Artikel A');
  await userEvent.selectOptions(screen.getByRole('combobox'), 'Tech');
  await userEvent.click(screen.getByRole('button', { name: 'Instavol' }));
  expect(screen.getByRole('searchbox')).toHaveValue('');
  expect(screen.getByRole('combobox')).toHaveValue('');
  expect(window.scrollTo).toHaveBeenCalledWith({ top: 0 });
});

test('clicking retry calls the reprocess endpoint and updates the item', async () => {
  const fetchMock = vi.fn().mockResolvedValue({
    json: async () => ({ ...fixture[1], status: 'done', summary: 'Nu wel gelukt' }),
  });
  vi.stubGlobal('fetch', fetchMock);
  render(<LinksBrowser initialLinks={fixture} />);
  await chooseAction('Opnieuw verwerken', moreButton(1));
  expect(fetchMock).toHaveBeenCalledWith('/api/links/2/reprocess', expect.objectContaining({ method: 'POST' }));
  await screen.findByText('Nu wel gelukt');
});

const pendingItem: LinkRow = {
  ...fixture[0],
  id: '3',
  kind: 'link',
  url: 'https://c.example/nieuw',
  title: null,
  status: 'pending',
  summary: null,
  category: null,
};

test('pressing Enter with a url in the search box saves it, adds it on top and clears the box', async () => {
  const fetchMock = vi.fn((_url: string, init?: RequestInit) =>
    Promise.resolve(
      init?.method === 'POST'
        ? { ok: true, json: async () => pendingItem }
        : { ok: true, json: async () => ({ links: [pendingItem, ...fixture] }) },
    ),
  );
  vi.stubGlobal('fetch', fetchMock);
  render(<LinksBrowser initialLinks={fixture} />);
  await userEvent.type(screen.getByRole('searchbox'), 'https://c.example/nieuw{Enter}');
  expect(fetchMock).toHaveBeenCalledWith(
    '/api/links',
    expect.objectContaining({ method: 'POST', body: JSON.stringify({ url: 'https://c.example/nieuw' }) }),
  );
  await screen.findByText('https://c.example/nieuw');
  expect(screen.getByText('Wordt verwerkt...')).toBeInTheDocument();
  expect(screen.getByRole('searchbox')).toHaveValue('');
  expect(screen.queryByText('Bewaar deze link')).not.toBeInTheDocument();
});

test('pressing Enter with normal search text does not save anything', async () => {
  const fetchMock = vi.fn().mockResolvedValue({ ok: true, json: async () => ({ links: fixture }) });
  vi.stubGlobal('fetch', fetchMock);
  render(<LinksBrowser initialLinks={fixture} />);
  await userEvent.type(screen.getByRole('searchbox'), 'gewone zoekterm{Enter}');
  expect(fetchMock).not.toHaveBeenCalledWith('/api/links', expect.objectContaining({ method: 'POST' }));
});

test('items are grouped under date headings, newest group first', () => {
  const older = { ...fixture[1], createdAt: new Date(Date.now() - 7 * 24 * 60 * 60 * 1000) };
  render(<LinksBrowser initialLinks={[fixture[0], older]} />);
  const headings = screen.getAllByRole('heading', { level: 2 }).map((h) => h.textContent);
  expect(headings).toEqual(['Vandaag', 'Vorige week']);
});

describe('jumping between date groups', () => {
  const older = { ...fixture[1], createdAt: new Date(Date.now() - 7 * 24 * 60 * 60 * 1000) };
  let scrollIntoView: ReturnType<typeof vi.fn>;

  beforeEach(() => {
    scrollIntoView = vi.fn();
    Element.prototype.scrollIntoView = scrollIntoView as unknown as Element['scrollIntoView'];
  });

  test('tapping a heading lists all groups with their counts, and choosing one scrolls to it', async () => {
    const { container } = render(<LinksBrowser initialLinks={[fixture[0], older]} />);
    await userEvent.click(screen.getByRole('button', { name: 'Vandaag, kies een periode' }));
    const menu = screen.getByRole('menu', { name: 'Ga naar' });
    expect(menu).toHaveTextContent('Vandaag');
    expect(menu).toHaveTextContent('Vorige week');
    await userEvent.click(screen.getByRole('menuitem', { name: 'Vorige week (1)' }));
    expect(scrollIntoView).toHaveBeenCalledTimes(1);
    expect(scrollIntoView.mock.contexts[0]).toBe(container.querySelector('section[data-group="Vorige week"]'));
    expect(screen.queryByRole('menu')).not.toBeInTheDocument();
  });

  test('Escape closes the list without scrolling', async () => {
    render(<LinksBrowser initialLinks={[fixture[0], older]} />);
    await userEvent.click(screen.getByRole('button', { name: 'Vandaag, kies een periode' }));
    await userEvent.keyboard('{Escape}');
    expect(scrollIntoView).not.toHaveBeenCalled();
    expect(screen.queryByRole('menu')).not.toBeInTheDocument();
  });
});

describe('research with Claude', () => {
  afterEach(() => {
    Reflect.deleteProperty(navigator, 'share');
    Reflect.deleteProperty(navigator, 'clipboard');
  });

  test('opens a menu, and the chosen focus shares a matching prompt', async () => {
    const share = vi.fn().mockResolvedValue(undefined);
    Object.defineProperty(navigator, 'share', { value: share, configurable: true });
    render(<LinksBrowser initialLinks={fixture} />);
    await chooseAction('AI-onderzoek', moreButton(0));
    expect(screen.getByRole('dialog', { name: 'Onderzoek met AI' })).toBeInTheDocument();
    await userEvent.click(screen.getByRole('button', { name: 'Factcheck' }));
    const { text } = share.mock.calls[0][0];
    expect(text).toContain('Titel: Artikel A');
    expect(text).toContain('Betrouwbaarheid:');
    expect(text).not.toContain('Context:');
    expect(screen.queryByRole('dialog')).not.toBeInTheDocument();
  });

  test('Annuleren closes the menu without sharing', async () => {
    const share = vi.fn();
    Object.defineProperty(navigator, 'share', { value: share, configurable: true });
    render(<LinksBrowser initialLinks={fixture} />);
    await chooseAction('AI-onderzoek', moreButton(0));
    await userEvent.click(screen.getByRole('button', { name: 'Annuleren' }));
    expect(share).not.toHaveBeenCalled();
    expect(screen.queryByRole('dialog')).not.toBeInTheDocument();
  });

  test('without share support the prompt is copied', async () => {
    const writeText = vi.fn().mockResolvedValue(undefined);
    Object.defineProperty(navigator, 'clipboard', { value: { writeText }, configurable: true });
    render(<LinksBrowser initialLinks={fixture} />);
    await chooseAction('AI-onderzoek', moreButton(0));
    await userEvent.click(screen.getByRole('button', { name: 'Alles' }));
    expect(writeText).toHaveBeenCalledWith(expect.stringContaining('Ik wil dit artikel verder onderzoeken.'));
    await screen.findByRole('button', { name: 'Gekopieerd' });
  });
});

describe('logging out', () => {
  test('asks for confirmation in a centered dialog and then signs out', async () => {
    const fetchMock = vi.fn().mockResolvedValue({ ok: true });
    vi.stubGlobal('fetch', fetchMock);
    render(<LinksBrowser initialLinks={fixture} />);
    await userEvent.click(screen.getByRole('button', { name: 'Instellingen' }));
    await userEvent.click(screen.getByRole('menuitem', { name: 'Uitloggen' }));
    const dialog = screen.getByRole('alertdialog', { name: 'Uitloggen?' });
    expect(dialog).toHaveTextContent('Weet je zeker dat je wilt uitloggen?');
    expect(signOut).not.toHaveBeenCalled();
    await userEvent.click(within(dialog).getByRole('button', { name: 'Uitloggen' }));
    expect(signOut).toHaveBeenCalledTimes(1);
    expect(routerReplace).toHaveBeenCalledWith('/login');
  });

  test('cancelling keeps you logged in', async () => {
    const fetchMock = vi.fn();
    vi.stubGlobal('fetch', fetchMock);
    render(<LinksBrowser initialLinks={fixture} />);
    await userEvent.click(screen.getByRole('button', { name: 'Instellingen' }));
    await userEvent.click(screen.getByRole('menuitem', { name: 'Uitloggen' }));
    await userEvent.click(within(screen.getByRole('alertdialog')).getByRole('button', { name: 'Annuleren' }));
    expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument();
    expect(signOut).not.toHaveBeenCalled();
  });
});

describe('compact header on scroll', () => {
  let observerCallback: (entries: Partial<IntersectionObserverEntry>[]) => void;

  beforeEach(() => {
    vi.stubGlobal(
      'IntersectionObserver',
      class {
        constructor(callback: typeof observerCallback) {
          observerCallback = callback;
        }
        observe() {}
        disconnect() {}
      },
    );
  });

  test('turns compact once the top of the page scrolls out of view, and back again', async () => {
    const { container } = render(<LinksBrowser initialLinks={fixture} />);
    const page = container.querySelector('main')!;
    expect(page).toHaveAttribute('data-compact', 'false');
    act(() => observerCallback([{ isIntersecting: false }]));
    expect(page).toHaveAttribute('data-compact', 'true');
    act(() => observerCallback([{ isIntersecting: true }]));
    expect(page).toHaveAttribute('data-compact', 'false');
  });

  test('renders fine without IntersectionObserver support', () => {
    vi.stubGlobal('IntersectionObserver', undefined);
    render(<LinksBrowser initialLinks={fixture} />);
    expect(screen.getByText('Artikel A')).toBeInTheDocument();
  });
});

describe('sharing an item', () => {
  afterEach(() => {
    Reflect.deleteProperty(navigator, 'share');
    Reflect.deleteProperty(navigator, 'clipboard');
    Reflect.deleteProperty(navigator, 'platform');
    Reflect.deleteProperty(navigator, 'maxTouchPoints');
  });

  test('opens the share sheet with title, date, category, summary and url in one text', async () => {
    const share = vi.fn().mockResolvedValue(undefined);
    Object.defineProperty(navigator, 'share', { value: share, configurable: true });
    render(<LinksBrowser initialLinks={fixture} />);
    await chooseAction('Delen', moreButton(0));
    expect(share).toHaveBeenCalledTimes(1);
    const { text, url } = share.mock.calls[0][0];
    expect(url).toBeUndefined();
    const lines = text.split('\n');
    expect(lines[0]).toBe('Artikel A');
    expect(lines[1]).toMatch(/^.+ \| Tech$/);
    expect(lines[2]).toBe('Samenvatting A');
    expect(lines[3]).toBe('https://a.example');
    expect(lines).toHaveLength(4);
  });

  test('on a Mac the url is also passed separately, so apps that only take links show up', async () => {
    const share = vi.fn().mockResolvedValue(undefined);
    Object.defineProperty(navigator, 'share', { value: share, configurable: true });
    Object.defineProperty(navigator, 'platform', { value: 'MacIntel', configurable: true });
    Object.defineProperty(navigator, 'maxTouchPoints', { value: 0, configurable: true });
    render(<LinksBrowser initialLinks={fixture} />);
    await chooseAction('Delen', moreButton(0));
    const { text, url } = share.mock.calls[0][0];
    expect(url).toBe('https://a.example');
    expect(text).toContain('Samenvatting A');
  });

  test('an iPad (MacIntel with touch) keeps sharing text only, like iOS', async () => {
    const share = vi.fn().mockResolvedValue(undefined);
    Object.defineProperty(navigator, 'share', { value: share, configurable: true });
    Object.defineProperty(navigator, 'platform', { value: 'MacIntel', configurable: true });
    Object.defineProperty(navigator, 'maxTouchPoints', { value: 5, configurable: true });
    render(<LinksBrowser initialLinks={fixture} />);
    await chooseAction('Delen', moreButton(0));
    expect(share.mock.calls[0][0].url).toBeUndefined();
  });

  test('cancelling the share sheet is silently ignored', async () => {
    const share = vi.fn().mockRejectedValue(new DOMException('cancelled', 'AbortError'));
    Object.defineProperty(navigator, 'share', { value: share, configurable: true });
    render(<LinksBrowser initialLinks={fixture} />);
    await chooseAction('Delen', moreButton(0));
    expect(screen.queryByRole('button', { name: 'Gekopieerd' })).not.toBeInTheDocument();
  });

  test('without share support it copies the text and shows "Gekopieerd"', async () => {
    const writeText = vi.fn().mockResolvedValue(undefined);
    Object.defineProperty(navigator, 'clipboard', { value: { writeText }, configurable: true });
    render(<LinksBrowser initialLinks={fixture} />);
    await chooseAction('Delen', moreButton(1));
    expect(writeText).toHaveBeenCalledWith(expect.stringContaining('Artikel B'));
    expect(writeText.mock.calls[0][0]).not.toContain('Kon pagina niet ophalen');
    await screen.findByRole('button', { name: 'Gekopieerd' });
  });
});

describe('auto-refresh while items are pending', () => {
  beforeEach(() => {
    vi.useFakeTimers({ shouldAdvanceTime: true });
  });

  afterEach(() => {
    vi.useRealTimers();
  });

  test('refetches every 3 seconds and shows the title once processing is done', async () => {
    const done = { ...pendingItem, status: 'done', title: 'Nieuw artikel', summary: 'Klaar', category: 'Tech' };
    const fetchMock = vi.fn().mockResolvedValue({ ok: true, json: async () => ({ links: [done, ...fixture] }) });
    vi.stubGlobal('fetch', fetchMock);
    render(<LinksBrowser initialLinks={[pendingItem, ...fixture]} />);
    expect(screen.getByText('https://c.example/nieuw')).toBeInTheDocument();
    await vi.advanceTimersByTimeAsync(3000);
    await screen.findByText('Nieuw artikel');
    expect(screen.queryByText('https://c.example/nieuw')).not.toBeInTheDocument();
  });

  test('does not refetch when nothing is pending', async () => {
    const fetchMock = vi.fn();
    vi.stubGlobal('fetch', fetchMock);
    render(<LinksBrowser initialLinks={fixture} />);
    await vi.advanceTimersByTimeAsync(10_000);
    expect(fetchMock).not.toHaveBeenCalled();
  });

  test('stops refetching after 2 minutes even if items stay pending', async () => {
    const fetchMock = vi.fn().mockResolvedValue({ ok: true, json: async () => ({ links: [pendingItem] }) });
    vi.stubGlobal('fetch', fetchMock);
    render(<LinksBrowser initialLinks={[pendingItem]} />);
    await vi.advanceTimersByTimeAsync(2 * 60 * 1000 + 3000);
    const callsAtTimeout = fetchMock.mock.calls.length;
    expect(callsAtTimeout).toBeGreaterThan(0);
    await vi.advanceTimersByTimeAsync(30_000);
    expect(fetchMock.mock.calls.length).toBe(callsAtTimeout);
  });
});

test('clicking delete and confirming calls the delete endpoint and removes the item', async () => {
  const fetchMock = vi.fn().mockResolvedValue({ ok: true });
  vi.stubGlobal('fetch', fetchMock);
  render(<LinksBrowser initialLinks={fixture} />);
  await chooseAction('Verwijderen', moreButton(0));
  expect(fetchMock).not.toHaveBeenCalled();
  await userEvent.click(within(screen.getByRole('alertdialog', { name: 'Item verwijderen?' })).getByRole('button', { name: 'Verwijderen' }));
  expect(fetchMock).toHaveBeenCalledWith('/api/links/1', expect.objectContaining({ method: 'DELETE' }));
  await waitFor(() => expect(screen.queryByText('Artikel A')).not.toBeInTheDocument());
  expect(screen.getByText('Artikel B')).toBeInTheDocument();
});

test('cancelling the delete confirmation keeps the item and does not call the endpoint', async () => {
  const fetchMock = vi.fn();
  vi.stubGlobal('fetch', fetchMock);
  render(<LinksBrowser initialLinks={fixture} />);
  await chooseAction('Verwijderen', moreButton(0));
  await userEvent.click(within(screen.getByRole('alertdialog')).getByRole('button', { name: 'Annuleren' }));
  expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument();
  expect(fetchMock).not.toHaveBeenCalled();
  expect(screen.getByText('Artikel A')).toBeInTheDocument();
});

describe('pull-to-refresh in the home-screen app', () => {
  function pull(fromY: number, toY: number) {
    fireEvent.touchStart(window, { touches: [{ clientY: fromY }] });
    fireEvent.touchMove(window, { touches: [{ clientY: toY }] });
    fireEvent.touchEnd(window, { touches: [] });
  }

  afterEach(() => {
    delete (navigator as Navigator & { standalone?: boolean }).standalone;
  });

  test('pulling down far enough refetches the list', async () => {
    Object.defineProperty(navigator, 'standalone', { value: true, configurable: true });
    const fetchMock = vi.fn().mockResolvedValue({ json: async () => ({ links: [fixture[0]] }) });
    vi.stubGlobal('fetch', fetchMock);
    render(<LinksBrowser initialLinks={fixture} />);
    pull(100, 300);
    await waitFor(() => expect(fetchMock).toHaveBeenCalledWith('/api/links?'));
    await waitFor(() => expect(screen.queryByText('Artikel B')).not.toBeInTheDocument());
  });

  test('a short pull does not refetch', () => {
    Object.defineProperty(navigator, 'standalone', { value: true, configurable: true });
    const fetchMock = vi.fn();
    vi.stubGlobal('fetch', fetchMock);
    render(<LinksBrowser initialLinks={fixture} />);
    pull(100, 150);
    expect(fetchMock).not.toHaveBeenCalled();
  });

  test('in the Safari browser the gesture is left to Safari', () => {
    const fetchMock = vi.fn();
    vi.stubGlobal('fetch', fetchMock);
    render(<LinksBrowser initialLinks={fixture} />);
    pull(100, 300);
    expect(fetchMock).not.toHaveBeenCalled();
  });
});

test('the refresh button refetches the list', async () => {
  const fetchMock = vi.fn().mockResolvedValue({ json: async () => ({ links: [fixture[0]] }) });
  vi.stubGlobal('fetch', fetchMock);
  render(<LinksBrowser initialLinks={fixture} />);
  await userEvent.click(screen.getByRole('button', { name: 'Verversen' }));
  expect(fetchMock).toHaveBeenCalledWith('/api/links?');
  await waitFor(() => expect(screen.queryByText('Artikel B')).not.toBeInTheDocument());
});

test('the settings menu opens the share-token sheet (and the menu closes)', async () => {
  vi.stubGlobal('fetch', vi.fn().mockResolvedValue({ ok: true, json: async () => ({ exists: false }) }));
  render(<LinksBrowser initialLinks={fixture} />);
  await userEvent.click(screen.getByRole('button', { name: 'Instellingen' }));
  await userEvent.click(screen.getByRole('menuitem', { name: 'Token voor opslaan-snelkoppeling' }));
  expect(screen.queryByRole('menu')).not.toBeInTheDocument();
  expect(screen.getByRole('dialog', { name: 'Token voor opslaan-snelkoppeling' })).toBeInTheDocument();
  await userEvent.click(screen.getByRole('button', { name: 'Sluiten' }));
  expect(screen.queryByRole('dialog')).not.toBeInTheDocument();
});

test('a link without an address (bad data) does not break the whole list', () => {
  const broken = { ...fixture[0], id: 'no-url', url: null, title: 'Zonder adres' } as unknown as LinkRow;
  render(<LinksBrowser initialLinks={[broken, ...fixture]} />);
  expect(screen.getByText('Zonder adres')).toBeInTheDocument();
  expect(screen.getByText('Artikel A')).toBeInTheDocument();
});

describe('changing the password', () => {
  async function fillIn(current: string, next: string, repeat: string) {
    await userEvent.click(screen.getByRole('button', { name: 'Instellingen' }));
    await userEvent.click(screen.getByRole('menuitem', { name: 'Wachtwoord wijzigen' }));
    await userEvent.type(screen.getByLabelText('Huidig wachtwoord'), current);
    await userEvent.type(screen.getByLabelText('Nieuw wachtwoord'), next);
    await userEvent.type(screen.getByLabelText('Herhaal nieuw wachtwoord'), repeat);
    await userEvent.click(screen.getByRole('button', { name: 'Bewaar' }));
  }

  beforeEach(() => {
    changePassword.mockReset();
  });

  test('sends current and new password, and confirms the change', async () => {
    changePassword.mockResolvedValue({ data: {}, error: null });
    render(<LinksBrowser initialLinks={fixture} />);
    await fillIn('geheim', 'nieuw-wachtwoord', 'nieuw-wachtwoord');
    expect(changePassword).toHaveBeenCalledWith({
      currentPassword: 'geheim',
      newPassword: 'nieuw-wachtwoord',
      // Changing the password is what you do when a device is lost: everything else gets signed out.
      revokeOtherSessions: true,
    });
    expect(await screen.findByText('Je wachtwoord is gewijzigd')).toBeInTheDocument();
  });

  test('opens as a dialog in the middle of the page (the menu closes) and Escape closes it', async () => {
    render(<LinksBrowser initialLinks={fixture} />);
    await userEvent.click(screen.getByRole('button', { name: 'Instellingen' }));
    await userEvent.click(screen.getByRole('menuitem', { name: 'Wachtwoord wijzigen' }));
    expect(screen.queryByRole('menu')).not.toBeInTheDocument();
    expect(screen.getByRole('dialog', { name: 'Wachtwoord wijzigen' })).toBeInTheDocument();
    await userEvent.keyboard('{Escape}');
    expect(screen.queryByRole('dialog')).not.toBeInTheDocument();
  });

  test('different new passwords are caught before anything is sent', async () => {
    render(<LinksBrowser initialLinks={fixture} />);
    await fillIn('geheim', 'nieuw-wachtwoord', 'iets-anders1');
    expect(screen.getByRole('alert')).toHaveTextContent('niet gelijk');
    expect(changePassword).not.toHaveBeenCalled();
  });

  test('a new password shorter than 8 characters is caught before anything is sent', async () => {
    render(<LinksBrowser initialLinks={fixture} />);
    await fillIn('geheim', '1234567', '1234567');
    expect(screen.getByRole('alert')).toHaveTextContent('Nieuw wachtwoord moet minstens 8 tekens zijn');
    expect(changePassword).not.toHaveBeenCalled();
  });

  test.each([
    ['an error result', () => changePassword.mockResolvedValue({ data: null, error: { status: 400, message: 'Invalid password' } })],
    ['a thrown auth error', () => changePassword.mockRejectedValue(Object.assign(new Error('Invalid password'), { status: 400 }))],
  ])('a rejected change (%s) says the current password is wrong', async (_name, arrange) => {
    arrange();
    render(<LinksBrowser initialLinks={fixture} />);
    await fillIn('fout', 'nieuw-wachtwoord', 'nieuw-wachtwoord');
    expect(await screen.findByRole('alert')).toHaveTextContent('Huidig wachtwoord klopt niet');
  });

  test('an unavailable service is not reported as a wrong current password', async () => {
    changePassword.mockResolvedValue({ data: null, error: { status: 503, message: 'x' } });
    render(<LinksBrowser initialLinks={fixture} />);
    await fillIn('geheim', 'nieuw-wachtwoord', 'nieuw-wachtwoord');
    expect(await screen.findByRole('alert')).toHaveTextContent('Het lukt nu even niet, probeer het later opnieuw');
  });

  test('a failed connection is not reported as a wrong password', async () => {
    changePassword.mockRejectedValue(new TypeError('Failed to fetch'));
    render(<LinksBrowser initialLinks={fixture} />);
    await fillIn('geheim', 'nieuw-wachtwoord', 'nieuw-wachtwoord');
    expect(await screen.findByRole('alert')).toHaveTextContent('Geen verbinding, probeer het opnieuw');
  });
});

describe('the reader', () => {
  const article: LinkRow = {
    ...fixture[0],
    id: '9',
    kind: 'link',
    url: 'https://www.theverge.com/news/akai',
    title: 'Akai is embracing vibe-coded mods',
    imageUrl: 'https://cdn.example/akai.jpg',
    byline: "Terrence O'Brien",
    publishedAt: new Date('2026-10-28T09:00:00Z'),
    readingMinutes: 2,
  };

  test('a saved article shows its thumbnail and reading time, and the title opens the text', async () => {
    const fetchMock = vi.fn().mockResolvedValue({ ok: true, json: async () => ({ html: '<p>De volledige tekst</p>' }) });
    vi.stubGlobal('fetch', fetchMock);
    const { container } = render(<LinksBrowser initialLinks={[article]} />);
    expect(screen.getByText('2 min. leestijd')).toBeInTheDocument();
    expect(container.querySelector('img[src="https://cdn.example/akai.jpg"]')).toBeInTheDocument();

    await userEvent.click(screen.getByRole('link', { name: 'Akai is embracing vibe-coded mods' }));
    const reader = screen.getByRole('dialog', { name: 'Akai is embracing vibe-coded mods' });
    expect(fetchMock).toHaveBeenCalledWith('/api/links/9/content');
    expect(await screen.findByText('De volledige tekst')).toBeInTheDocument();
    expect(reader).toHaveTextContent("www.theverge.com · Terrence O'Brien · 28 oktober 2026 · 2 min. leestijd");
    expect(screen.getByRole('link', { name: 'Origineel openen' })).toHaveAttribute('href', article.url);
  });

  test('Terug and Escape close the reader', async () => {
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue({ ok: true, json: async () => ({ html: '<p>Tekst</p>' }) }));
    render(<LinksBrowser initialLinks={[article]} />);
    await userEvent.click(screen.getByRole('link', { name: article.title! }));
    await userEvent.click(screen.getByRole('button', { name: 'Terug' }));
    // Slides out first, then closes.
    expect(screen.getByRole('dialog')).toHaveAttribute('data-closing', 'true');
    await waitFor(() => expect(screen.queryByRole('dialog')).not.toBeInTheDocument());

    await userEvent.click(screen.getByRole('link', { name: article.title! }));
    await userEvent.keyboard('{Escape}');
    expect(screen.queryByRole('dialog')).not.toBeInTheDocument();
  });

  test('when the text cannot be loaded it points to the original', async () => {
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue({ ok: false, status: 404, json: async () => ({}) }));
    render(<LinksBrowser initialLinks={[article]} />);
    await userEvent.click(screen.getByRole('link', { name: article.title! }));
    expect(await screen.findByRole('link', { name: 'Open het origineel' })).toHaveAttribute('href', article.url);
  });

  test('the category label sits above the title', () => {
    render(<LinksBrowser initialLinks={[article]} />);
    const chip = screen.getByRole('button', { name: 'Categorie Tech' });
    const title = screen.getByRole('link', { name: article.title! });
    expect(chip.compareDocumentPosition(title) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy();
  });

  test('the top bar shares the item and opens the AI research menu', async () => {
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue({ ok: true, json: async () => ({ html: '<p>Tekst</p>' }) }));
    const share = vi.fn().mockResolvedValue(undefined);
    Object.defineProperty(navigator, 'share', { value: share, configurable: true });
    render(<LinksBrowser initialLinks={[article]} />);
    await userEvent.click(screen.getByRole('link', { name: article.title! }));
    const reader = screen.getByRole('dialog', { name: article.title! });

    await chooseAction('Delen', within(reader).getByRole('button', { name: 'Meer' }));
    expect(share).toHaveBeenCalledWith(expect.objectContaining({ text: expect.stringContaining(article.url!) }));

    await chooseAction('AI-onderzoek', within(reader).getByRole('button', { name: 'Meer' }));
    expect(screen.getByRole('dialog', { name: 'Onderzoek met AI' })).toBeInTheDocument();
    Object.defineProperty(navigator, 'share', { value: undefined, configurable: true });
  });

  test('deleting from the top bar removes the item and closes the reader', async () => {
    const fetchMock = vi.fn((_url: string, init?: RequestInit) =>
      Promise.resolve(init?.method === 'DELETE' ? { ok: true } : { ok: true, json: async () => ({ html: '<p>Tekst</p>' }) }),
    );
    vi.stubGlobal('fetch', fetchMock);
    render(<LinksBrowser initialLinks={[article]} />);
    await userEvent.click(screen.getByRole('link', { name: article.title! }));
    await chooseAction('Verwijderen', within(screen.getByRole('dialog')).getByRole('button', { name: 'Meer' }));
    await userEvent.click(within(screen.getByRole('alertdialog')).getByRole('button', { name: 'Verwijderen' }));

    expect(fetchMock).toHaveBeenCalledWith('/api/links/9', expect.objectContaining({ method: 'DELETE' }));
    await waitFor(() => expect(screen.queryByRole('dialog')).not.toBeInTheDocument());
    expect(screen.queryByText(article.title!)).not.toBeInTheDocument();
  });

  test('an item without saved text keeps opening the site itself', async () => {
    render(<LinksBrowser initialLinks={fixture} />);
    await userEvent.click(screen.getByRole('link', { name: 'Artikel A' }));
    expect(screen.queryByRole('dialog')).not.toBeInTheDocument();
  });
});

describe('tags', () => {
  test('adding a tag from the menu saves it and shows it on the card', async () => {
    const fetchMock = vi.fn((url: string, init?: RequestInit) => {
      if (url === '/api/tags') return Promise.resolve({ json: async () => ({ tags: ['koken'] }) });
      const tags = JSON.parse(String(init?.body)).tags;
      return Promise.resolve({ ok: true, json: async () => ({ ...fixture[0], tags }) });
    });
    vi.stubGlobal('fetch', fetchMock);
    render(<LinksBrowser initialLinks={fixture} />);

    await chooseAction('Tags toevoegen', moreButton(0));
    const sheet = screen.getByRole('dialog', { name: 'Tags' });
    await userEvent.type(within(sheet).getByRole('textbox', { name: 'Nieuwe tag' }), 'weekend{Enter}');

    expect(fetchMock).toHaveBeenCalledWith('/api/links/1', expect.objectContaining({ method: 'PATCH', body: JSON.stringify({ tags: ['weekend'] }) }));
    expect(await within(sheet).findByRole('button', { name: 'Tag weekend verwijderen' })).toBeInTheDocument();

    // A tag used before is one tap away
    await userEvent.click(within(sheet).getByRole('button', { name: 'koken' }));
    expect(fetchMock).toHaveBeenLastCalledWith('/api/links/1', expect.objectContaining({ body: JSON.stringify({ tags: ['weekend', 'koken'] }) }));

    await userEvent.click(within(sheet).getByRole('button', { name: 'Klaar' }));
    const [tagList] = await screen.findAllByRole('list', { name: 'Tags' });
    expect(within(tagList).getByRole('button', { name: 'koken' })).toBeInTheDocument();
  });

  test('the browser back button closes the tag page without leaving Instavol', async () => {
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue({ json: async () => ({ tags: [] }) }));
    const back = vi.spyOn(window.history, 'back').mockImplementation(() => {});
    const push = vi.spyOn(window.history, 'pushState');
    render(<LinksBrowser initialLinks={fixture} />);
    await userEvent.click(screen.getAllByRole('button', { name: 'Tags toevoegen' })[0]);
    expect(push).toHaveBeenLastCalledWith({ instavol: 'tags' }, '');

    act(() => {
      window.dispatchEvent(new PopStateEvent('popstate', { state: null }));
    });
    expect(screen.queryByRole('dialog', { name: 'Tags' })).not.toBeInTheDocument();
    expect(back).not.toHaveBeenCalled();
  });

  test('the list underneath is left alone, so Klaar needs no scroll position to be restored', async () => {
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue({ json: async () => ({ tags: [] }) }));
    const scrollTo = vi.fn();
    vi.stubGlobal('scrollTo', scrollTo);
    Object.defineProperty(window, 'scrollY', { value: 480, configurable: true });
    const back = vi.spyOn(window.history, 'back').mockImplementation(() => {});
    render(<LinksBrowser initialLinks={fixture} />);

    await userEvent.click(screen.getAllByRole('button', { name: 'Tags toevoegen' })[0]);
    // The overview stays rendered underneath the tag page: nothing is hidden, nothing is scrolled.
    expect(screen.getByRole('dialog', { name: 'Tags' })).toBeInTheDocument();
    expect(screen.getByRole('link', { name: 'Artikel A' })).toBeInTheDocument();
    expect(scrollTo).not.toHaveBeenCalled();

    await userEvent.click(screen.getByRole('button', { name: 'Klaar' }));
    await waitFor(() => expect(back).toHaveBeenCalledTimes(1));
    expect(screen.queryByRole('dialog', { name: 'Tags' })).not.toBeInTheDocument();
    expect(screen.getByRole('link', { name: 'Artikel A' })).toBeInTheDocument();
    expect(scrollTo).not.toHaveBeenCalled();
    Object.defineProperty(window, 'scrollY', { value: 0, configurable: true });
  });

  test('tags opened from the reader return to the reader, not to the overview', async () => {
    const article = { ...fixture[0], readingMinutes: 2 };
    vi.stubGlobal(
      'fetch',
      vi.fn((url: string) => Promise.resolve({ ok: true, json: async () => (url === '/api/tags' ? { tags: [] } : { html: '<p>Tekst</p>' }) })),
    );
    const back = vi.spyOn(window.history, 'back').mockImplementation(() => {});
    render(<LinksBrowser initialLinks={[article]} />);
    await userEvent.click(screen.getByRole('link', { name: article.title! }));
    const reader = screen.getByRole('dialog', { name: article.title! });
    await chooseAction('Tags toevoegen', within(reader).getByRole('button', { name: 'Meer' }));
    expect(screen.getByRole('dialog', { name: 'Tags' })).toBeInTheDocument();

    // Klaar removes the tag page's history entry; going back lands on the reader's entry.
    await userEvent.click(screen.getByRole('button', { name: 'Klaar' }));
    await waitFor(() => expect(back).toHaveBeenCalledTimes(1));
    act(() => {
      window.dispatchEvent(new PopStateEvent('popstate', { state: { instavol: 'reader' } }));
    });
    expect(screen.queryByRole('dialog', { name: 'Tags' })).not.toBeInTheDocument();
    expect(screen.getByRole('dialog', { name: article.title! })).toBeInTheDocument();
  });

  test('the "+" after the tags on a card opens the tag editor', async () => {
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue({ json: async () => ({ tags: [] }) }));
    render(<LinksBrowser initialLinks={[{ ...fixture[0], tags: ['weekend'] }, fixture[1]]} />);
    await userEvent.click(screen.getAllByRole('button', { name: 'Tags toevoegen' })[0]);
    expect(screen.getByRole('dialog', { name: 'Tags' })).toBeInTheDocument();
  });

  test('a card without tags also shows the "+"', async () => {
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue({ json: async () => ({ tags: [] }) }));
    render(<LinksBrowser initialLinks={fixture} />);
    expect(screen.getAllByRole('button', { name: 'Tags toevoegen' })).toHaveLength(fixture.length);
    await userEvent.click(screen.getAllByRole('button', { name: 'Tags toevoegen' })[0]);
    expect(screen.getByRole('dialog', { name: 'Tags' })).toBeInTheDocument();
  });

  test('tapping a tag on a card filters on it, and tapping the filter stops it', async () => {
    const fetchMock = vi.fn().mockResolvedValue({ json: async () => ({ links: [fixture[0]] }) });
    vi.stubGlobal('fetch', fetchMock);
    render(<LinksBrowser initialLinks={[{ ...fixture[0], tags: ['weekend'] }, fixture[1]]} />);

    await userEvent.click(screen.getByRole('button', { name: 'weekend' }));
    await waitFor(() => expect(fetchMock).toHaveBeenCalledWith(expect.stringContaining('tag=weekend')));

    await userEvent.click(screen.getByRole('button', { name: 'Stop filter op tag weekend' }));
    await waitFor(() => expect(fetchMock).toHaveBeenLastCalledWith('/api/links?'));
  });

  test('the reader shows category and tags, and a tag goes back to the filtered list', async () => {
    const fetchMock = vi.fn((url: string) =>
      Promise.resolve({ ok: true, json: async () => (url.startsWith('/api/links?') ? { links: [] } : { html: '<p>Tekst</p>' }) }),
    );
    vi.stubGlobal('fetch', fetchMock);
    const item = { ...fixture[0], readingMinutes: 2, tags: ['weekend'] };
    render(<LinksBrowser initialLinks={[item]} />);
    await userEvent.click(screen.getByRole('link', { name: item.title! }));
    const reader = screen.getByRole('dialog', { name: item.title! });
    expect(within(reader).getByRole('button', { name: 'Categorie Tech' })).toBeInTheDocument();

    await userEvent.click(within(reader).getByRole('button', { name: 'weekend' }));
    expect(screen.queryByRole('dialog')).not.toBeInTheDocument();
    await waitFor(() => expect(fetchMock).toHaveBeenCalledWith(expect.stringContaining('tag=weekend')));
  });
});

test('a card shows how many notes the item has', () => {
  const note = (id: string) => ({ id, text: 'x', createdAt: '2026-11-01T12:00:00.000Z' });
  render(<LinksBrowser initialLinks={[{ ...fixture[0], notes: [note('a'), note('b')] }, { ...fixture[1], notes: [note('c')] }]} />);
  expect(screen.getByText('2 notities')).toBeInTheDocument();
  expect(screen.getByText('1 notitie')).toBeInTheDocument();
});

const noteItem: LinkRow = {
  ...fixture[0],
  id: '4',
  kind: 'note',
  url: null,
  title: null,
  status: 'pending',
  summary: null,
  category: null,
  notes: [{ id: 'n1', text: 'Bel de loodgieter', createdAt: '2026-11-13T10:00:00Z' }],
};

test('the plus button saves a loose note and shows a card without a link', async () => {
  const fetchMock = vi.fn((_url: string, init?: RequestInit) =>
    Promise.resolve(
      init?.method === 'POST'
        ? { ok: true, json: async () => noteItem }
        : { ok: true, json: async () => ({ links: [noteItem, ...fixture] }) },
    ),
  );
  vi.stubGlobal('fetch', fetchMock);
  render(<LinksBrowser initialLinks={fixture} />);
  await userEvent.click(screen.getByRole('button', { name: 'Afbeelding of notitie toevoegen' }));
  await userEvent.type(screen.getByRole('textbox', { name: 'Notitie' }), 'Bel de loodgieter');
  await userEvent.click(screen.getByRole('button', { name: 'Notitie bewaren' }));
  expect(fetchMock).toHaveBeenCalledWith(
    '/api/links',
    expect.objectContaining({ method: 'POST', body: JSON.stringify({ text: 'Bel de loodgieter' }) }),
  );
  await waitFor(() => expect(screen.queryByRole('dialog', { name: 'Toevoegen' })).not.toBeInTheDocument());
  expect(screen.getByText('Notitie')).toBeInTheDocument();
  // The text itself is readable on the card, without a "1 notitie" counter.
  expect(screen.getByText('Bel de loodgieter')).toBeInTheDocument();
  expect(screen.queryByText('1 notitie')).not.toBeInTheDocument();
});

test('pasting an image into the search box uploads it as form data', async () => {
  const imageItem: LinkRow = { ...noteItem, id: '5', kind: 'image', title: 'Afbeelding', notes: [], status: 'done' };
  const fetchMock = vi.fn((_url: string, init?: RequestInit) =>
    Promise.resolve(
      init?.method === 'POST'
        ? { ok: true, json: async () => imageItem }
        : { ok: true, json: async () => ({ links: [imageItem, ...fixture] }) },
    ),
  );
  vi.stubGlobal('fetch', fetchMock);
  render(<LinksBrowser initialLinks={fixture} />);
  const file = new File(['x'], 'shot.png', { type: 'image/png' });
  fireEvent.paste(screen.getByRole('searchbox'), { clipboardData: { files: [file] } });
  await waitFor(() =>
    expect(fetchMock).toHaveBeenCalledWith('/api/links', expect.objectContaining({ method: 'POST', body: expect.any(FormData) })),
  );
  await screen.findByText('Afbeelding');
});

test('Naam wijzigen in the item menu renames the card', async () => {
  const renamed = { ...fixture[0], title: 'Mijn eigen naam' };
  const fetchMock = vi.fn((_url: string, init?: RequestInit) =>
    Promise.resolve({ ok: true, json: async () => (init?.method === 'PATCH' ? renamed : { links: fixture }) }),
  );
  vi.stubGlobal('fetch', fetchMock);
  render(<LinksBrowser initialLinks={fixture} />);
  await userEvent.click(screen.getAllByRole('button', { name: /meer/i })[0]);
  await userEvent.click(screen.getByRole('menuitem', { name: /Naam wijzigen/ }));
  const input = screen.getByRole('textbox', { name: 'Naam' });
  await userEvent.clear(input);
  await userEvent.type(input, 'Mijn eigen naam');
  await userEvent.click(screen.getByRole('button', { name: 'Bewaar' }));
  expect(fetchMock).toHaveBeenCalledWith(
    `/api/links/${fixture[0].id}`,
    expect.objectContaining({ method: 'PATCH', body: JSON.stringify({ title: 'Mijn eigen naam' }) }),
  );
  await screen.findByText('Mijn eigen naam');
});

test('a tap on an uploaded image opens the reader with the whole picture', async () => {
  const image: LinkRow = { ...noteItem, id: '6', kind: 'image', title: 'Mijn screenshot', status: 'done', notes: [], imageUrl: '/api/links/6/image' };
  vi.stubGlobal('fetch', vi.fn(() => Promise.resolve({ ok: true, json: async () => ({ links: [image] }) })));
  render(<LinksBrowser initialLinks={[image]} />);
  // The picture has an empty alt text, so it has no role to look it up by.
  await userEvent.click(document.querySelector('li img')!);
  const reader = screen.getByRole('dialog', { name: 'Mijn screenshot' });
  expect(reader.querySelector('img')).toHaveAttribute('src', '/api/links/6/image');
});
;

test('Bewerken changes the name and the text of a note card in one go', async () => {
  const edited: LinkRow = { ...noteItem, title: 'Loodgieter', notes: [{ ...noteItem.notes[0], text: 'Bel de loodgieter morgen' }] };
  const fetchMock = vi.fn((_url: string, init?: RequestInit) =>
    Promise.resolve({ ok: true, json: async () => (init?.method === 'PATCH' ? edited : { links: [noteItem] }) }),
  );
  vi.stubGlobal('fetch', fetchMock);
  render(<LinksBrowser initialLinks={[noteItem]} />);
  await userEvent.click(screen.getAllByRole('button', { name: /meer/i })[0]);
  await userEvent.click(screen.getByRole('menuitem', { name: /Bewerken/ }));
  const box = screen.getByRole('textbox', { name: 'Notitie' });
  expect(box).toHaveValue('Bel de loodgieter');
  await userEvent.type(screen.getByRole('textbox', { name: 'Naam' }), 'Loodgieter');
  await userEvent.clear(box);
  await userEvent.type(box, 'Bel de loodgieter morgen');
  await userEvent.click(screen.getByRole('button', { name: 'Bewaar' }));
  expect(fetchMock).toHaveBeenCalledWith(
    `/api/links/${noteItem.id}`,
    expect.objectContaining({ method: 'PATCH', body: JSON.stringify({ title: 'Loodgieter', text: 'Bel de loodgieter morgen' }) }),
  );
  await screen.findByText('Bel de loodgieter morgen');
  expect(screen.getByText('Loodgieter')).toBeInTheDocument();
});

test('an uploaded image can get a name and an optional note, shown on its card', async () => {
  const image: LinkRow = { ...noteItem, id: '7', kind: 'image', title: 'Afbeelding', notes: [], status: 'done', imageUrl: '/api/links/7/image' };
  const edited: LinkRow = { ...image, title: 'Het bonnetje', notes: [{ id: 'n2', text: 'Voor de belasting', createdAt: '2026-11-13T10:00:00Z' }] };
  const fetchMock = vi.fn((_url: string, init?: RequestInit) =>
    Promise.resolve({ ok: true, json: async () => (init?.method === 'PATCH' ? edited : { links: [image] }) }),
  );
  vi.stubGlobal('fetch', fetchMock);
  render(<LinksBrowser initialLinks={[image]} />);
  await userEvent.click(screen.getAllByRole('button', { name: /meer/i })[0]);
  await userEvent.click(screen.getByRole('menuitem', { name: /Bewerken/ }));
  await userEvent.clear(screen.getByRole('textbox', { name: 'Naam' }));
  await userEvent.type(screen.getByRole('textbox', { name: 'Naam' }), 'Het bonnetje');
  await userEvent.type(screen.getByRole('textbox', { name: 'Notitie' }), 'Voor de belasting');
  await userEvent.click(screen.getByRole('button', { name: 'Bewaar' }));
  expect(fetchMock).toHaveBeenCalledWith(
    '/api/links/7',
    expect.objectContaining({ method: 'PATCH', body: JSON.stringify({ title: 'Het bonnetje', text: 'Voor de belasting' }) }),
  );
  await screen.findByText('Voor de belasting');
});

test('a note can get a picture from the Bewerken sheet and shows it on its card', async () => {
  const withImage: LinkRow = { ...noteItem, imageUrl: '/api/links/4/image?v=1' };
  const fetchMock = vi.fn((_url: string, init?: RequestInit) =>
    Promise.resolve({ ok: true, json: async () => (init?.method === 'POST' ? withImage : { links: [noteItem] }) }),
  );
  vi.stubGlobal('fetch', fetchMock);
  render(<LinksBrowser initialLinks={[noteItem]} />);
  await userEvent.click(screen.getAllByRole('button', { name: /meer/i })[0]);
  await userEvent.click(screen.getByRole('menuitem', { name: /Bewerken/ }));
  expect(screen.getByRole('button', { name: 'Afbeelding toevoegen' })).toBeInTheDocument();
  await userEvent.upload(
    screen.getByLabelText('Afbeelding kiezen voor deze notitie'),
    new File(['x'], 'foto.png', { type: 'image/png' }),
  );
  await waitFor(() =>
    expect(fetchMock).toHaveBeenCalledWith('/api/links/4/image', expect.objectContaining({ method: 'POST', body: expect.any(FormData) })),
  );
  await screen.findByRole('button', { name: 'Afbeelding vervangen' });
  expect(screen.getByRole('button', { name: 'Afbeelding verwijderen' })).toBeInTheDocument();
});

describe('opening a note or image in the reader', () => {
  const note: LinkRow = {
    ...noteItem,
    title: 'Kraan',
    imageUrl: '/api/links/4/image?v=1',
    notes: [{ id: 'n1', text: 'Eerste alinea\nmet regeleinde\n\nTweede <b>alinea</b>', createdAt: '2026-11-13T10:00:00Z' }],
  };

  beforeEach(() => {
    vi.stubGlobal('fetch', vi.fn(() => Promise.resolve({ ok: true, json: async () => ({ links: [note] }) })));
  });

  test('a tap on the card text opens the reader with the picture and the whole text, without fetching an article', async () => {
    render(<LinksBrowser initialLinks={[note]} />);
    await userEvent.click(screen.getAllByText(/Eerste alinea/)[0]);
    const reader = screen.getByRole('dialog', { name: 'Kraan' });
    expect(within(reader).getByRole('heading', { name: 'Kraan' })).toBeInTheDocument();
    expect(reader.querySelector('img')).toHaveAttribute('src', '/api/links/4/image?v=1');
    expect(within(reader).getByText(/Tweede/)).toBeInTheDocument();
    // The text is shown as text, not as markup.
    expect(within(reader).getByText('Tweede <b>alinea</b>')).toBeInTheDocument();
    expect(within(reader).queryByText('Artikel laden...')).not.toBeInTheDocument();
    expect(within(reader).queryByRole('button', { name: 'Notitie toevoegen' })).not.toBeInTheDocument();
    expect(within(reader).queryByRole('link', { name: 'Origineel openen' })).not.toBeInTheDocument();
    expect(vi.mocked(fetch)).not.toHaveBeenCalledWith(expect.stringContaining('/content'));
  });

  test('the title also opens the reader', async () => {
    render(<LinksBrowser initialLinks={[note]} />);
    await userEvent.click(screen.getByRole('button', { name: 'Kraan' }));
    expect(screen.getByRole('dialog', { name: 'Kraan' })).toBeInTheDocument();
  });

  test('while text on the card is selected, a tap does not open the reader', async () => {
    render(<LinksBrowser initialLinks={[note]} />);
    vi.spyOn(window, 'getSelection').mockReturnValue({ toString: () => 'Eerste' } as Selection);
    await userEvent.click(screen.getAllByText(/Eerste alinea/)[0]);
    expect(screen.queryByRole('dialog', { name: 'Kraan' })).not.toBeInTheDocument();
    vi.restoreAllMocks();
  });
});

test('a long note has no "Lees meer" on the card; the reader shows all of it', async () => {
  const longNote: LinkRow = {
    ...noteItem,
    title: 'Lang',
    notes: [{ id: 'n9', text: `${'regel\n'.repeat(40)}de allerlaatste regel`, createdAt: '2026-11-13T10:00:00Z' }],
  };
  vi.stubGlobal('fetch', vi.fn(() => Promise.resolve({ ok: true, json: async () => ({ links: [longNote] }) })));
  render(<LinksBrowser initialLinks={[longNote]} />);
  expect(screen.queryByRole('button', { name: /Lees meer|Minder/ })).not.toBeInTheDocument();
  await userEvent.click(screen.getByRole('button', { name: 'Lang' }));
  const reader = screen.getByRole('dialog', { name: 'Lang' });
  expect(within(reader).getByText(/de allerlaatste regel/)).toBeInTheDocument();
});

test('in the reader a tap on the picture of a note shows it fullscreen, and Escape closes only that', async () => {
  const note: LinkRow = { ...noteItem, title: 'Kraan', imageUrl: '/api/links/4/image?v=1' };
  vi.stubGlobal('fetch', vi.fn(() => Promise.resolve({ ok: true, json: async () => ({ links: [note] }) })));
  render(<LinksBrowser initialLinks={[note]} />);
  await userEvent.click(screen.getByRole('button', { name: 'Kraan' }));
  await userEvent.click(screen.getByRole('button', { name: 'Afbeelding op volledig scherm bekijken' }));
  const zoom = screen.getByRole('dialog', { name: 'Kraan (volledig scherm)' });
  expect(within(zoom).getByRole('img')).toHaveAttribute('src', '/api/links/4/image?v=1');
  await userEvent.keyboard('{Escape}');
  expect(screen.queryByRole('dialog', { name: 'Kraan (volledig scherm)' })).not.toBeInTheDocument();
  expect(screen.getByRole('dialog', { name: 'Kraan' })).toBeInTheDocument();
  await userEvent.click(screen.getByRole('button', { name: 'Afbeelding op volledig scherm bekijken' }));
  await userEvent.click(screen.getByRole('button', { name: 'Sluiten' }));
  expect(screen.queryByRole('dialog', { name: 'Kraan (volledig scherm)' })).not.toBeInTheDocument();
});

describe('sharing a note or an image', () => {
  const share = vi.fn().mockResolvedValue(undefined);
  const note: LinkRow = {
    ...noteItem,
    title: 'Bel de loodgieter',
    status: 'done',
    notes: [{ id: 'n1', text: 'Bel de loodgieter\nvraag naar de prijs', createdAt: '2026-11-13T10:00:00Z' }],
  };

  beforeEach(() => {
    share.mockClear();
    Object.defineProperty(navigator, 'share', { value: share, configurable: true });
  });

  afterEach(() => {
    Reflect.deleteProperty(navigator, 'share');
    Reflect.deleteProperty(navigator, 'canShare');
  });

  test('a note shares its own text, without repeating its name', async () => {
    vi.stubGlobal('fetch', vi.fn(() => Promise.resolve({ ok: true, json: async () => ({ links: [note] }) })));
    render(<LinksBrowser initialLinks={[note]} />);
    await chooseAction('Delen', moreButton(0));
    expect(share).toHaveBeenCalledWith({ text: 'Bel de loodgieter\nvraag naar de prijs' });
  });

  test('a note with its own name shares the name above the text', async () => {
    const named = { ...note, title: 'Klusjes' };
    vi.stubGlobal('fetch', vi.fn(() => Promise.resolve({ ok: true, json: async () => ({ links: [named] }) })));
    render(<LinksBrowser initialLinks={[named]} />);
    await chooseAction('Delen', moreButton(0));
    expect(share).toHaveBeenCalledWith({ text: 'Klusjes\n\nBel de loodgieter\nvraag naar de prijs' });
  });

  test('a note with a picture shares the picture as a file together with the text', async () => {
    const withImage = { ...note, imageUrl: '/api/links/4/image?v=1' };
    const fetchMock = vi.fn((url: string) =>
      Promise.resolve(
        url.includes('/image')
          ? { ok: true, blob: async () => new Blob(['x'], { type: 'image/jpeg' }) }
          : { ok: true, json: async () => ({ links: [withImage] }) },
      ),
    );
    vi.stubGlobal('fetch', fetchMock);
    Object.defineProperty(navigator, 'canShare', { value: () => true, configurable: true });
    render(<LinksBrowser initialLinks={[withImage]} />);
    await chooseAction('Delen', moreButton(0));
    const arg = share.mock.calls[0][0];
    expect(arg.text).toBe('Bel de loodgieter\nvraag naar de prijs');
    expect(arg.files).toHaveLength(1);
    expect(arg.files[0]).toMatchObject({ name: 'Bel de loodgieter.jpg', type: 'image/jpeg' });
  });

  test('an image without a note shares just the file, and without file support nothing is shared', async () => {
    const image: LinkRow = { ...noteItem, id: '8', kind: 'image', title: 'Afbeelding 13 nov. 2026', status: 'done', notes: [], imageUrl: '/api/links/8/image' };
    const fetchMock = vi.fn((url: string) =>
      Promise.resolve(
        url.includes('/image')
          ? { ok: true, blob: async () => new Blob(['x'], { type: 'image/png' }) }
          : { ok: true, json: async () => ({ links: [image] }) },
      ),
    );
    vi.stubGlobal('fetch', fetchMock);
    Object.defineProperty(navigator, 'canShare', { value: () => true, configurable: true });
    const { unmount } = render(<LinksBrowser initialLinks={[image]} />);
    await chooseAction('Delen', moreButton(0));
    expect(share.mock.calls[0][0]).toEqual({ files: [expect.objectContaining({ name: 'Afbeelding 13 nov 2026.png' })] });
    unmount();

    share.mockClear();
    Object.defineProperty(navigator, 'canShare', { value: () => false, configurable: true });
    render(<LinksBrowser initialLinks={[image]} />);
    await chooseAction('Delen', moreButton(0));
    expect(share).not.toHaveBeenCalled();
  });
});

test('a link in a note card can be clicked and opens in a new tab, without opening the reader', async () => {
  const quote: LinkRow = {
    ...noteItem,
    title: 'Citaat',
    notes: [{ id: 'n5', text: 'Een mooi stukje\n\nhttps://a.example/artikel', createdAt: '2026-11-13T10:00:00Z' }],
  };
  render(<LinksBrowser initialLinks={[quote]} />);
  const anchor = screen.getByRole('link', { name: 'https://a.example/artikel' });
  expect(anchor).toHaveAttribute('href', 'https://a.example/artikel');
  expect(anchor).toHaveAttribute('target', '_blank');
  anchor.addEventListener('click', (event) => event.preventDefault());
  await userEvent.click(anchor);
  expect(screen.queryByRole('dialog', { name: 'Citaat' })).not.toBeInTheDocument();
});

test('in the reader the link in a loose note can be clicked', async () => {
  const quote: LinkRow = {
    ...noteItem,
    title: 'Citaat',
    notes: [{ id: 'n5', text: 'Een mooi stukje\n\nhttps://a.example/artikel', createdAt: '2026-11-13T10:00:00Z' }],
  };
  vi.stubGlobal('fetch', vi.fn(() => Promise.resolve({ ok: true, json: async () => ({ links: [quote] }) })));
  render(<LinksBrowser initialLinks={[quote]} />);
  await userEvent.click(screen.getByRole('button', { name: 'Citaat' }));
  const reader = screen.getByRole('dialog', { name: 'Citaat' });
  const anchor = within(reader).getByRole('link', { name: 'https://a.example/artikel' });
  expect(anchor).toHaveAttribute('href', 'https://a.example/artikel');
  expect(anchor).toHaveAttribute('target', '_blank');
});

test('the reading settings also change the letters of the cards', async () => {
  render(<LinksBrowser initialLinks={fixture} />);
  await userEvent.click(screen.getByRole('button', { name: 'Weergave' }));
  await userEvent.click(screen.getByRole('radio', { name: 'Zonder' }));
  expect(screen.getByRole('main')).toHaveAttribute('data-font', 'sans');
  localStorage.clear();
});

// Photos saved together: one item, its pictures at /p/1, /p/2 and so on.
function collage(count: number): LinkRow {
  const photoUrls = Array.from({ length: count }, (_, index) => `/p/${index + 1}`);
  return { ...noteItem, id: '9', kind: 'image', title: 'Uitje', status: 'done', notes: [], imageUrl: '/p/1', photoUrls };
}

describe('a collage', () => {
  function renderList(items: LinkRow[]) {
    vi.stubGlobal('fetch', vi.fn(() => Promise.resolve({ ok: true, json: async () => ({ links: items }) })));
    render(<LinksBrowser initialLinks={items} />);
  }

  test.each([
    [2, 2, null],
    [3, 3, null],
    [4, 4, null],
    [5, 4, '+1'],
    [7, 4, '+3'],
  ])('of %i photos shows %i tiles', (count, tiles, more) => {
    renderList([collage(count)]);
    expect(document.querySelectorAll('li img')).toHaveLength(tiles);
    if (more) expect(screen.getByText(more)).toBeInTheDocument();
    else expect(screen.queryByText(/^\+\d/)).not.toBeInTheDocument();
  });

  test('a list saved before collages existed still shows its picture', () => {
    const old = { ...collage(1) } as Partial<LinkRow>;
    delete old.photoUrls;
    renderList([old as LinkRow]);
    expect(document.querySelectorAll('li img')).toHaveLength(1);
    expect(document.querySelector('li img')).toHaveAttribute('src', '/p/1');
  });

  test('a tap on any tile opens the reader', async () => {
    renderList([collage(3)]);
    await userEvent.click(document.querySelectorAll('li img')[1]);
    expect(screen.getByRole('dialog', { name: 'Uitje' })).toBeInTheDocument();
  });

  test.each([
    [1, true],
    [2, false],
  ])('with %i photos can have its picture replaced: %s', async (count, replaceable) => {
    renderList([collage(count)]);
    await chooseAction('Bewerken', moreButton(0));
    expect(screen.getByRole('textbox', { name: 'Naam' })).toHaveValue('Uitje');
    expect(screen.queryByRole('button', { name: 'Afbeelding vervangen' }) !== null).toBe(replaceable);
  });

  describe('sharing', () => {
    const share = vi.fn().mockResolvedValue(undefined);
    beforeEach(() => {
      share.mockClear();
      Object.defineProperty(navigator, 'share', { value: share, configurable: true });
      Object.defineProperty(navigator, 'canShare', { value: () => true, configurable: true });
    });
    afterEach(() => {
      Reflect.deleteProperty(navigator, 'share');
      Reflect.deleteProperty(navigator, 'canShare');
    });

    test.each([
      ['all photos as files', null, ['Uitje.jpg', 'Uitje 2.jpg', 'Uitje 3.jpg']],
      ['the rest when one cannot be fetched', '/p/2', ['Uitje.jpg', 'Uitje 3.jpg']],
    ])('hands over %s', async (_name, broken, names) => {
      const item = collage(3);
      vi.stubGlobal(
        'fetch',
        vi.fn((url: string) =>
          Promise.resolve(
            url.startsWith('/p/')
              ? { ok: url !== broken, blob: async () => new Blob(['x'], { type: 'image/jpeg' }) }
              : { ok: true, json: async () => ({ links: [item] }) },
          ),
        ),
      );
      render(<LinksBrowser initialLinks={[item]} />);
      await chooseAction('Delen', moreButton(0));
      await waitFor(() => expect(share).toHaveBeenCalled());
      expect(share.mock.calls[0][0].files.map((file: File) => file.name)).toEqual(names);
    });
  });
});

describe('saving several photos at once', () => {
  const files = (count: number) =>
    Array.from({ length: count }, (_, index) => new File(['x'], `${index + 1}.jpg`, { type: 'image/jpeg' }));

  // Answers like the server: photos with one itemId pile up in one item. `broken` names the files that fail.
  function stubServer(broken: Set<string>) {
    const sent: { name: string; itemId: string | null; photoId: string | null }[] = [];
    const saved: string[] = [];
    vi.stubGlobal(
      'fetch',
      vi.fn(async (_url: string, init?: RequestInit) => {
        if (init?.method !== 'POST') return { ok: true, json: async () => ({ links: fixture }) };
        const form = init.body as FormData;
        const name = (form.get('file') as File).name;
        sent.push({ name, itemId: form.get('itemId') as string | null, photoId: form.get('photoId') as string | null });
        if (broken.has(name)) return { ok: false, status: 500, json: async () => ({}) };
        saved.push(`/p/${name}`);
        return { ok: true, json: async () => ({ ...collage(1), photoUrls: [...saved], imageUrl: saved[0] }) };
      }),
    );
    return sent;
  }

  async function choose(chosen: File[]) {
    render(<LinksBrowser initialLinks={fixture} />);
    await userEvent.click(screen.getByRole('button', { name: 'Afbeelding of notitie toevoegen' }));
    await userEvent.upload(screen.getByLabelText('Afbeeldingen kiezen', { selector: 'input' }), chosen);
  }
  const sheet = () => screen.queryByRole('dialog', { name: 'Toevoegen' });

  test('makes one item of them, sent one after the other', async () => {
    const sent = stubServer(new Set());
    await choose(files(3));
    await waitFor(() => expect(sheet()).not.toBeInTheDocument());
    expect(sent.map((photo) => photo.name)).toEqual(['1.jpg', '2.jpg', '3.jpg']);
    expect(new Set(sent.map((photo) => photo.itemId)).size).toBe(1);
    expect(sent[0].itemId).toMatch(/^[0-9a-f-]{36}$/);
    expect(new Set(sent.map((photo) => photo.photoId)).size).toBe(3);
    expect(screen.getAllByText('Uitje')).toHaveLength(1);
    expect(document.querySelectorAll('li img')).toHaveLength(3);
  });

  test('a single photo is sent without ids, as before', async () => {
    const sent = stubServer(new Set());
    await choose(files(1));
    await waitFor(() => expect(sheet()).not.toBeInTheDocument());
    expect(sent).toEqual([{ name: '1.jpg', itemId: null, photoId: null }]);
  });

  test('also works by pasting', async () => {
    const sent = stubServer(new Set());
    render(<LinksBrowser initialLinks={fixture} />);
    fireEvent.paste(screen.getByRole('searchbox'), { clipboardData: { files: files(2) } });
    await waitFor(() => expect(sent).toHaveLength(2));
    expect(sent[0].itemId).not.toBeNull();
    expect(sent[1].itemId).toBe(sent[0].itemId);
  });

  test('more than ten are refused', async () => {
    const sent = stubServer(new Set());
    await choose(files(11));
    expect(await screen.findByText("Kies maximaal 10 foto's.")).toBeInTheDocument();
    expect(sent).toHaveLength(0);
  });

  test('a photo that fails does not stop the rest, and Opnieuw sends only that one', async () => {
    const broken = new Set(['2.jpg']);
    const sent = stubServer(broken);
    await choose(files(3));
    expect(await screen.findByText("2 van 3 foto's bewaard.")).toBeInTheDocument();
    broken.clear();
    await userEvent.click(screen.getByRole('button', { name: 'Opnieuw' }));
    await waitFor(() => expect(sheet()).not.toBeInTheDocument());
    expect(sent).toHaveLength(4);
    expect(sent[3]).toEqual(sent[1]);
  });

  test('when pasted photos all fail, the sheet opens to say so', async () => {
    stubServer(new Set(['1.jpg', '2.jpg']));
    render(<LinksBrowser initialLinks={fixture} />);
    fireEvent.paste(screen.getByRole('searchbox'), { clipboardData: { files: files(2) } });
    expect(await screen.findByText("De foto's konden niet bewaard worden.")).toBeInTheDocument();
    expect(screen.getByRole('button', { name: 'Opnieuw' })).toBeInTheDocument();
  });

  test('closing the sheet forgets what was left', async () => {
    stubServer(new Set(['2.jpg']));
    await choose(files(2));
    await screen.findByText("1 van 2 foto's bewaard.");
    await userEvent.click(within(sheet()!.parentElement!).getByRole('button', { name: 'Annuleren' }));
    await userEvent.click(screen.getByRole('button', { name: 'Afbeelding of notitie toevoegen' }));
    expect(screen.queryByRole('button', { name: 'Opnieuw' })).not.toBeInTheDocument();
  });
});
