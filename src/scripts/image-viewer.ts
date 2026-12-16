/**
 * Opens pictures of a project page in a large view. A click on the large picture
 * zooms to its full size if the window is smaller than that; otherwise it closes.
 */
const VIEWER_CLASS = 'image-viewer';
const PICTURE_NAME = 'project-picture';
const MAX_UPSCALE = 2;
/** Zooming in has to be worth a click. */
const MIN_ZOOM = 1.25;

const initImageViewer = () => {
  const viewer = document.createElement('dialog');
  const stage = document.createElement('div');
  const picture = document.createElement('img');
  const caption = document.createElement('p');
  const closeButton = document.createElement('button');
  let source: HTMLImageElement | null = null;
  let fittedWidth = 0;

  viewer.className = VIEWER_CLASS;
  stage.className = `${VIEWER_CLASS}__stage`;
  picture.className = `${VIEWER_CLASS}__picture`;
  caption.className = `${VIEWER_CLASS}__caption`;
  closeButton.className = `${VIEWER_CLASS}__close`;
  closeButton.type = 'button';
  closeButton.textContent = '×';
  stage.append(picture, caption);
  viewer.append(closeButton, stage);
  document.body.append(viewer);

  const canZoom = () => picture.naturalWidth > fittedWidth * MIN_ZOOM;

  const fitPicture = () => {
    const { naturalWidth, naturalHeight } = picture;
    const margin = Math.min(48, window.innerWidth * 0.04);
    const captionSpace = caption.textContent ? 72 : 0;
    const scale = Math.min(
      (window.innerWidth - margin * 2) / naturalWidth,
      (window.innerHeight - margin * 2 - captionSpace) / naturalHeight,
      MAX_UPSCALE
    );

    fittedWidth = naturalWidth * scale;
    picture.style.width = `${fittedWidth}px`;
    viewer.classList.remove('is-zoomed');
    viewer.classList.toggle('can-zoom', canZoom());
  };

  /** Moves the picture between the page and the viewer. */
  const morph = (from: HTMLElement, to: HTMLElement, update: () => void) => {
    const reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;

    if (reduceMotion || !document.startViewTransition) {
      update();
      return;
    }

    from.style.viewTransitionName = PICTURE_NAME;

    const transition = document.startViewTransition(() => {
      from.style.viewTransitionName = '';
      update();
      to.style.viewTransitionName = PICTURE_NAME;
    });

    void transition.finished.finally(() => {
      to.style.viewTransitionName = '';
    });
  };

  const open = async (image: HTMLImageElement) => {
    source = image;
    picture.src = image.currentSrc || image.src;
    picture.alt = image.alt;
    caption.textContent = image.closest('figure')?.querySelector('figcaption')?.textContent ?? '';
    viewer.setAttribute('aria-label', image.alt);
    closeButton.setAttribute('aria-label', document.documentElement.lang === 'de' ? 'Schließen' : 'Close');

    await picture.decode().catch(() => undefined);

    if (!picture.naturalWidth || viewer.open) {
      return;
    }

    morph(image, picture, () => {
      fitPicture();
      viewer.showModal();
    });
  };

  const close = () => {
    if (!viewer.open) {
      return;
    }

    if (source?.isConnected && !viewer.classList.contains('is-zoomed')) {
      morph(picture, source, () => viewer.close());
    } else {
      viewer.close();
    }
  };

  /** Zooms towards the clicked spot. */
  const toggleZoom = ({ clientX, clientY }: MouseEvent) => {
    const bounds = picture.getBoundingClientRect();
    const x = (clientX - bounds.left) / bounds.width;
    const y = (clientY - bounds.top) / bounds.height;
    const isZoomed = viewer.classList.toggle('is-zoomed');

    picture.style.width = `${isZoomed ? picture.naturalWidth : fittedWidth}px`;

    if (isZoomed) {
      const zoomed = picture.getBoundingClientRect();

      viewer.scrollTo({
        left: viewer.scrollLeft + zoomed.left + zoomed.width * x - window.innerWidth / 2,
        top: viewer.scrollTop + zoomed.top + zoomed.height * y - window.innerHeight / 2,
        behavior: 'instant'
      });
    }
  };

  document.addEventListener('click', ({ target }) => {
    const image = target instanceof Element && target.closest('.case-zoom')?.querySelector('img');

    if (image) {
      void open(image);
    }
  });

  viewer.addEventListener('click', (event) => {
    if (event.target === picture && canZoom()) {
      toggleZoom(event);
    } else {
      close();
    }
  });

  // Escape and the back gesture take the same way out.
  viewer.addEventListener('cancel', (event) => {
    event.preventDefault();
    close();
  });

  // The page behind stays where it is, and nobody draws on it.
  viewer.addEventListener('wheel', (event) => !viewer.classList.contains('is-zoomed') && event.preventDefault(), {
    passive: false
  });
  viewer.addEventListener('pointerdown', (event) => event.stopPropagation());

  window.addEventListener('resize', () => viewer.open && fitPicture());
  document.addEventListener('astro:before-swap', () => viewer.close());
};

export default initImageViewer;
