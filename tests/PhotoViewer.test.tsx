// @vitest-environment jsdom
import '@testing-library/jest-dom/vitest';
import { fireEvent, render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import PhotoViewer from '@/app/components/PhotoViewer';

// jsdom has no layout: every element is as wide as this.
let width = 400;
beforeEach(() => {
  width = 400;
  vi.spyOn(HTMLElement.prototype, 'clientWidth', 'get').mockImplementation(() => width);
});
afterEach(() => {
  vi.restoreAllMocks();
});

const urls = ['/p/1', '/p/2', '/p/3'];
function open(start: number, photos = urls) {
  const onClose = vi.fn();
  render(<PhotoViewer urls={photos} start={start} title="Uitje" onClose={onClose} />);
  return { onClose, track: screen.getByTestId('photo-track') };
}

test('opens at the tapped photo and follows swiping', () => {
  const { track } = open(1);
  expect(screen.getByRole('dialog', { name: 'Uitje (volledig scherm)' })).toBeInTheDocument();
  expect(track.scrollLeft).toBe(400);
  expect(screen.getByText('2 / 3')).toBeInTheDocument();
  track.scrollLeft = 800;
  fireEvent.scroll(track);
  expect(screen.getByText('3 / 3')).toBeInTheDocument();
});

test('turning the phone keeps the same photo', () => {
  const { track } = open(2);
  width = 800;
  // The browser may report the old position against the new width first.
  fireEvent.scroll(track);
  fireEvent(window, new Event('resize'));
  expect(track.scrollLeft).toBe(1600);
  expect(screen.getByText('3 / 3')).toBeInTheDocument();
});

test('the arrow keys go to the previous and next photo and stop at the ends', async () => {
  const { track } = open(1);
  await userEvent.keyboard('{ArrowRight}');
  expect(screen.getByText('3 / 3')).toBeInTheDocument();
  expect(track.scrollLeft).toBe(800);
  await userEvent.keyboard('{ArrowRight}');
  expect(screen.getByText('3 / 3')).toBeInTheDocument();
  await userEvent.keyboard('{ArrowLeft}{ArrowLeft}{ArrowLeft}');
  expect(screen.getByText('1 / 3')).toBeInTheDocument();
  expect(track.scrollLeft).toBe(0);
});

test('a single photo has no counter', () => {
  open(0, ['/p/1']);
  expect(screen.queryByText(/\d \/ \d/)).not.toBeInTheDocument();
});

test('the close button and a tap on the photo close it', async () => {
  const { onClose, track } = open(0);
  await userEvent.click(screen.getByRole('button', { name: 'Sluiten' }));
  expect(onClose).toHaveBeenCalledTimes(1);
  await userEvent.click(track.querySelector('img')!);
  expect(onClose).toHaveBeenCalledTimes(2);
});
