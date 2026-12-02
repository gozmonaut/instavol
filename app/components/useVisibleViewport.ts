'use client';

import { useEffect, useState } from 'react';

// The part of the screen that is actually visible: on iOS the on-screen keyboard covers the
// page instead of shrinking it, so a sheet pinned to the bottom ends up behind the keyboard.
// While `active` this
//  - freezes the page behind the sheet (so nothing behind it can scroll or shift, and iOS has no
//    page to pan), and puts the page back at the same place afterwards;
//  - reports the height that is visible above the keyboard. Only the height, and only when the
//    viewport resizes: positioning the sheet on scroll events made it jump.
export type VisibleViewport = { height: number; keyboardOpen: boolean };

export function useVisibleViewport(active: boolean): VisibleViewport | null {
  const [box, setBox] = useState<VisibleViewport | null>(null);

  useEffect(() => {
    if (!active) return;
    const body = document.body;
    const scrollY = window.scrollY;
    const before = { position: body.style.position, top: body.style.top, left: body.style.left, right: body.style.right };
    body.style.position = 'fixed';
    body.style.top = `-${scrollY}px`;
    body.style.left = '0';
    body.style.right = '0';
    return () => {
      body.style.position = before.position;
      body.style.top = before.top;
      body.style.left = before.left;
      body.style.right = before.right;
      if (scrollY > 0) window.scrollTo(0, scrollY);
    };
  }, [active]);

  useEffect(() => {
    const viewport = window.visualViewport;
    if (!active || !viewport) return;
    let frame = 0;
    const measure = () => {
      cancelAnimationFrame(frame);
      frame = requestAnimationFrame(() => {
        const height = Math.round(viewport.height);
        setBox((current) => {
          // More than ~120px hidden at the bottom: that is a keyboard, not a toolbar.
          const keyboardOpen = window.innerHeight - height > 120;
          return current && current.height === height && current.keyboardOpen === keyboardOpen ? current : { height, keyboardOpen };
        });
      });
    };
    // iOS pans the page up to show the focused field; the sheet stays put at the top instead.
    const unpan = () => {
      if (viewport.offsetTop !== 0 || window.scrollY !== 0) window.scrollTo(0, 0);
    };
    measure();
    viewport.addEventListener('resize', measure);
    viewport.addEventListener('scroll', unpan);
    return () => {
      cancelAnimationFrame(frame);
      viewport.removeEventListener('resize', measure);
      viewport.removeEventListener('scroll', unpan);
    };
  }, [active]);

  return active ? box : null;
}
