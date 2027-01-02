import type { LinkRow } from '@/lib/schema';

// Photos saved together are one item (a collage). Also used in the browser, so nothing from the database here.
export const MAX_PHOTOS = 10;

// Every picture of an item, in order: the photos of a collage, or the one picture, or none.
// `photoUrls` is missing in lists that a device kept from before collages existed.
export function itemPhotos(link: Pick<LinkRow, 'imageUrl'> & { photoUrls?: string[] }): string[] {
  if (link.photoUrls?.length) return link.photoUrls;
  return link.imageUrl ? [link.imageUrl] : [];
}
