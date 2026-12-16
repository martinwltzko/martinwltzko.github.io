const defaultImageCdnBase = 'https://res.cloudinary.com/deyhbmzlr/image/upload/portfolio';
const configuredImageCdnBase = import.meta.env.PUBLIC_IMAGE_CDN_BASE;
const imageCdnBase = (configuredImageCdnBase === undefined ? defaultImageCdnBase : configuredImageCdnBase)
  .trim()
  .replace(/\/$/, '');

/** `images/...` is served by the CDN, everything else (such as `media/...`) from `public/`. */
export const mediaUrl = (src: string) => {
  if (/^(https?:)?\/\//.test(src) || src.startsWith('data:')) {
    return src;
  }

  const path = src.replace(/^\/+/, '');

  return imageCdnBase && path.startsWith('images/') ? `${imageCdnBase}/${path}` : `/${path}`;
};

export const isVideo = (src: string) => src.endsWith('.mp4');
