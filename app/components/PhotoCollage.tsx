import styles from './PhotoCollage.module.css';

const MAX_TILES = 4;

// The photos of a collage on its card: two to four tiles in the shape of a single picture. The rest is
// counted on the last tile; the reader shows them all.
export default function PhotoCollage({ urls }: { urls: string[] }) {
  const tiles = urls.slice(0, MAX_TILES);
  const hidden = urls.length - tiles.length;
  return (
    <div className={styles.collage} data-count={tiles.length}>
      {tiles.map((url, index) => (
        <div key={url} className={styles.tile}>
          {/* A photo that fails to load leaves a grey tile, so the others keep their place. */}
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img
            src={url}
            alt=""
            loading="lazy"
            onError={(event) => {
              event.currentTarget.hidden = true;
            }}
          />
          {hidden > 0 && index === tiles.length - 1 && <span className={styles.more}>+{hidden}</span>}
        </div>
      ))}
    </div>
  );
}
