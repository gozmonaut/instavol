import LinksBrowser from '@/app/components/LinksBrowser';

// A static page, served straight from the CDN without waking a server function. LinksBrowser shows the
// list saved on this device right away and then fetches the current one from /api/links, which also
// sends visitors without a session to /login.
export default function Page() {
  return <LinksBrowser />;
}
