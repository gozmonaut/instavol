'use client';

import { useEffect, useState } from 'react';

// The part of the screen that is actually visible: on iOS the on-screen keyboard covers the
// page instead of shrinking it, so a sheet pinned to the bottom ends up behind the keyboard.
// While `active`, this tracks the visual viewport so a sheet can sit just above the keyboard.
export type VisibleViewport = { top: number; height: number; keyboardOpen: boolean };

export function useVisibleViewport(active: boolean): VisibleViewport | null {
  const [box, setBox] = useState<VisibleViewport | null>(null);

  useEffect(() => {
    const viewport = window.visualViewport;
    if (!active || !viewport) return;
    let frame = 0;
    const update = () => {
      cancelAnimationFrame(frame);
      frame = requestAnimationFrame(() => {
        setBox({
          top: viewport.offsetTop,
          height: viewport.height,
          // More than ~120px hidden at the bottom: that is a keyboard, not a toolbar.
          keyboardOpen: window.innerHeight - viewport.height > 120,
        });
      });
    };
    update();
    viewport.addEventListener('resize', update);
    viewport.addEventListener('scroll', update);
    return () => {
      cancelAnimationFrame(frame);
      viewport.removeEventListener('resize', update);
      viewport.removeEventListener('scroll', update);
    };
  }, [active]);

  return active ? box : null;
}
