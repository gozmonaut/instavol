'use client';

import { useEffect, useState, useSyncExternalStore } from 'react';
import cardStyles from '@/app/components/LinksBrowser.module.css';
import Reader from '@/app/components/Reader';
import readerStyles from '@/app/components/Reader.module.css';
import type { LinkRow } from '@/lib/schema';

type AppWindow = Window & {
  webkit?: { messageHandlers?: { instavol?: { postMessage: (message: AppMessage) => void } } };
};

type AppMessage = { type: 'changed' | 'unauthorized' } | { type: 'fullscreen'; open: boolean };

function tellApp(message: AppMessage) {
  (window as AppWindow).webkit?.messageHandlers?.instavol?.postMessage(message);
}

// The app then hides its own buttons above the article and holds back its back swipe.
function tellFullscreen(open: boolean) {
  tellApp({ type: 'fullscreen', open });
}

const subscribe = () => () => {};
const noClose = () => {};

function domainFromUrl(url: string | null): string {
  if (!url) return '';
  try {
    return new URL(url).hostname;
  } catch {
    return url;
  }
}

export default function EmbeddedReader({ link: initial }: { link: LinkRow }) {
  const [link, setLink] = useState(initial);
  // The reader takes its settings from this device's storage, so it can only be drawn in the browser.
  const inBrowser = useSyncExternalStore(subscribe, () => true, () => false);
  // The reader does its own requests; when one hears "not signed in", the app has to show its login.
  useEffect(() => {
    const original = window.fetch;
    window.fetch = async (...args) => {
      const response = await original(...args);
      if (response.status === 401) tellApp({ type: 'unauthorized' });
      return response;
    };
    return () => {
      window.fetch = original;
    };
  }, []);
  if (!inBrowser) return null;

  function changed(updated: LinkRow) {
    setLink(updated);
    tellApp({ type: 'changed' });
  }

  return (
    <Reader
      embedded
      link={link}
      domain={domainFromUrl(link.url)}
      actions={null}
      onClose={noClose}
      onChange={changed}
      onFullscreen={tellFullscreen}
      labels={
        Boolean(link.category || link.tags?.length) && (
          <>
            {link.category && <span className={cardStyles.chip}>{link.category}</span>}
            {link.tags?.length > 0 && (
              <ul className={readerStyles.tags} aria-label="Tags">
                {link.tags.map((tag) => (
                  <li key={tag}>
                    <span className={readerStyles.tag}>{tag}</span>
                  </li>
                ))}
              </ul>
            )}
          </>
        )
      }
    />
  );
}
