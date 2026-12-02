// @vitest-environment jsdom
import { act, renderHook } from '@testing-library/react';
import { useVisibleViewport } from '@/app/components/useVisibleViewport';

class FakeViewport extends EventTarget {
  height = 800;
  offsetTop = 0;
}

function setScrollY(value: number) {
  Object.defineProperty(window, 'scrollY', { value, configurable: true });
}

afterEach(() => {
  document.body.removeAttribute('style');
  vi.unstubAllGlobals();
  setScrollY(0);
});

test('freezes the page where it was while active and puts it back afterwards', () => {
  const scrollTo = vi.fn();
  vi.stubGlobal('scrollTo', scrollTo);
  setScrollY(320);
  const { rerender } = renderHook(({ active }) => useVisibleViewport(active), { initialProps: { active: false } });
  expect(document.body.style.position).toBe('');

  rerender({ active: true });
  expect(document.body.style.position).toBe('fixed');
  expect(document.body.style.top).toBe('-320px');

  rerender({ active: false });
  expect(document.body.style.position).toBe('');
  expect(document.body.style.top).toBe('');
  expect(scrollTo).toHaveBeenLastCalledWith(0, 320);
});

test('reports the visible height above the keyboard, and sends a panned page back to the top', async () => {
  const viewport = new FakeViewport();
  vi.stubGlobal('visualViewport', viewport);
  vi.stubGlobal('innerHeight', 800);
  vi.stubGlobal('requestAnimationFrame', (cb: FrameRequestCallback) => {
    cb(0);
    return 1;
  });
  const scrollTo = vi.fn();
  vi.stubGlobal('scrollTo', scrollTo);

  const { result } = renderHook(() => useVisibleViewport(true));
  expect(result.current).toEqual({ height: 800, keyboardOpen: false });

  await act(async () => {
    viewport.height = 450;
    viewport.dispatchEvent(new Event('resize'));
  });
  expect(result.current).toEqual({ height: 450, keyboardOpen: true });

  // The sheet is not moved on scroll; a panned page is just sent back to the top.
  viewport.offsetTop = 120;
  viewport.dispatchEvent(new Event('scroll'));
  expect(scrollTo).toHaveBeenCalledWith(0, 0);
  expect(result.current).toEqual({ height: 450, keyboardOpen: true });
});
