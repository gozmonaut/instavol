// Shown right away while the server fetches the links, so the app never sits on a blank screen.
export default function Loading() {
  return (
    <div
      aria-busy="true"
      aria-label="Laden"
      style={{
        maxWidth: 680,
        margin: '0 auto',
        padding: 'calc(12px + env(safe-area-inset-top)) max(16px, env(safe-area-inset-right)) 32px max(16px, env(safe-area-inset-left))',
      }}
    >
      {/* eslint-disable-next-line @next/next/no-img-element */}
      <img src="/instavol-logo-light.svg" alt="Instavol" className="on-light" style={{ display: 'block', height: 34 }} />
      {/* eslint-disable-next-line @next/next/no-img-element */}
      <img src="/instavol-logo-dark.svg" alt="" className="on-dark" style={{ display: 'block', height: 34 }} />
      <div style={{ height: 36, borderRadius: 10, background: 'var(--fill)', margin: '14px 0 20px' }} />
      {[0, 1, 2, 3].map((i) => (
        <div
          key={i}
          style={{
            height: 104,
            borderRadius: 16,
            background: 'var(--surface)',
            boxShadow: 'var(--card-shadow)',
            marginBottom: 12,
          }}
        />
      ))}
    </div>
  );
}
