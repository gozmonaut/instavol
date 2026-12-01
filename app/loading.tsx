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
      <style>{`
        @keyframes instavol-spin { to { transform: rotate(360deg); } }
        @keyframes instavol-fade-in { from { opacity: 0; } to { opacity: 1; } }
      `}</style>
      {/* A small spinner that only fades in after a moment, so a quick load shows no flash. */}
      <div
        style={{
          width: 22,
          height: 22,
          margin: '48px auto 0',
          borderRadius: '50%',
          border: '2px solid var(--fill)',
          borderTopColor: 'var(--text-tertiary)',
          opacity: 0,
          animation: 'instavol-spin 0.8s linear infinite, instavol-fade-in 300ms ease-out 200ms forwards',
        }}
      />
    </div>
  );
}
