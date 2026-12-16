/** Plays muted project videos while they are on screen. */
let observer: IntersectionObserver | undefined;

const initProjectVideos = () => {
  observer?.disconnect();

  if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
    return;
  }

  observer = new IntersectionObserver(
    (entries) =>
      entries.forEach(({ target, isIntersecting }) => {
        const video = target as HTMLVideoElement;

        if (isIntersecting) {
          void video.play().catch(() => undefined);
        } else {
          video.pause();
        }
      }),
    { threshold: 0.35 }
  );

  document.querySelectorAll<HTMLVideoElement>('[data-autoplay]').forEach((video) => {
    // Pages from the client router are parsed outside the window, where the browser
    // refuses to load the file. Ask again now that the video is in the document.
    if (video.networkState === HTMLMediaElement.NETWORK_NO_SOURCE) {
      video.load();
    }

    observer?.observe(video);
  });
};

export default initProjectVideos;
