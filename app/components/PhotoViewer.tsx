'use client';

import { createPortal } from 'react-dom';
import { useEffect, useLayoutEffect, useRef, useState } from 'react';
import styles from './PhotoViewer.module.css';

// The pictures of an item across the whole screen, one at a time. Swiping is the browser's own sideways
// scrolling with snap points, so it feels like the rest of the device; the arrow keys do the same.
// Escape is handled by the reader, which also has to know that it closes the photo and not itself.
export default function PhotoViewer({
  urls,
  start,
  title,
  onClose,
}: {
  urls: string[];
  start: number;
  title: string;
  onClose: () => void;
}) {
  const [index, setIndex] = useState(start);
  const current = useRef(start);
  const trackRef = useRef<HTMLDivElement>(null);
  // The width the photos were last lined up for.
  const width = useRef(0);

  function show(next: number) {
    current.current = next;
    setIndex(next);
  }

  // Before the first paint, so the tapped photo is there at once; and again when the phone is turned,
  // because every photo then starts at another place.
  useLayoutEffect(() => {
    function lineUp() {
      const track = trackRef.current!;
      width.current = track.clientWidth;
      track.scrollLeft = current.current * track.clientWidth;
    }
    lineUp();
    window.addEventListener('resize', lineUp);
    return () => window.removeEventListener('resize', lineUp);
  }, []);

  useEffect(() => {
    function onKeyDown(event: KeyboardEvent) {
      const step = event.key === 'ArrowRight' ? 1 : event.key === 'ArrowLeft' ? -1 : 0;
      if (!step) return;
      event.preventDefault();
      const next = Math.min(urls.length - 1, Math.max(0, current.current + step));
      show(next);
      const track = trackRef.current!;
      track.scrollLeft = next * track.clientWidth;
    }
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [urls.length]);

  function onScroll() {
    const track = trackRef.current!;
    // Turned, but not lined up again yet: the position still belongs to the old width.
    if (!track.clientWidth || track.clientWidth !== width.current) return;
    show(Math.min(urls.length - 1, Math.max(0, Math.round(track.scrollLeft / track.clientWidth))));
  }

  return createPortal(
    <div role="dialog" aria-modal="true" aria-label={`${title} (volledig scherm)`} className={styles.zoom} onClick={onClose}>
      <div ref={trackRef} className={styles.track} data-testid="photo-track" onScroll={onScroll}>
        {urls.map((url) => (
          <div key={url} className={styles.slide}>
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img src={url} alt={title} className={styles.zoomImg} />
          </div>
        ))}
      </div>
      {urls.length > 1 && (
        <p className={styles.counter} aria-live="polite">
          {`${index + 1} / ${urls.length}`}
        </p>
      )}
      <button
        type="button"
        className={styles.zoomClose}
        aria-label="Sluiten"
        autoFocus
        onClick={(event) => {
          event.stopPropagation();
          onClose();
        }}
      >
        <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.6" strokeLinecap="round" aria-hidden="true">
          <path d="M6 6l12 12M18 6L6 18" />
        </svg>
      </button>
    </div>,
    document.body,
  );
}
