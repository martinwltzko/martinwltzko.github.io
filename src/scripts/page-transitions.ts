/**
 * Pages change without a reload: linked pages are already in memory when a link is
 * clicked. Astro's client router then exchanges `main` and the footer links, while the
 * squared paper and the physics canvas stay where they are.
 *
 * Between the home page and a project, the picture travels while a highlighter
 * colours the paper (src/styles/transitions.css). The text never waits for either.
 */
import {
  TRANSITION_AFTER_PREPARATION,
  TRANSITION_AFTER_SWAP,
  TRANSITION_BEFORE_SWAP,
  TRANSITION_PAGE_LOAD,
  swapFunctions,
  type TransitionBeforePreparationEvent,
  type TransitionBeforeSwapEvent
} from 'astro:transitions/client';

const PICTURE_NAME = 'project-picture';
const PERSISTENT_PARTS = ['main', '.site-footer__inner'];

const root = document.documentElement;
const projectOf = ({ pathname }: URL) => pathname.match(/\/projects\/([^/]+)/)?.[1];
const projectHero = () => document.querySelector<HTMLElement>('.case-header + .case-media :is(img, video)');
const cardPicture = (id: string) => document.querySelector<HTMLElement>(`#${id} .project-card__asset`);
const rootValue = (name: string) => getComputedStyle(root).getPropertyValue(name).trim();

const findPicture = (page: URL, other: URL) => {
  const project = projectOf(page);
  const otherProject = projectOf(other);

  if (project && !otherProject) {
    return projectHero();
  }

  return !project && otherProject ? cardPicture(otherProject) : null;
};

const namePicture = (element: HTMLElement | null) => {
  const bounds = element?.getBoundingClientRect();

  if (element && bounds && bounds.bottom > 0 && bounds.top < window.innerHeight) {
    element.style.viewTransitionName = PICTURE_NAME;
  }

  return element;
};

/** Linked pages by path, fetched while the browser is idle. A click then needs no network. */
const pages = new Map<string, Promise<string | null>>();

const loadPage = (path: string) =>
  fetch(path)
    .then((response) => (response.ok && !response.redirected ? response.text() : null))
    .catch(() => null);

const loadLinkedPages = () => {
  document.querySelectorAll<HTMLAnchorElement>('main a[href^="/"]').forEach(({ pathname }) => {
    if (!pages.has(pathname)) {
      pages.set(pathname, loadPage(pathname));
    }
  });
};

const loadPictures = () => {
  document.querySelectorAll<HTMLElement>('[data-hero]').forEach(({ dataset }) => {
    new Image().src = dataset.hero ?? '';
  });
};

/** Distance from the top of the window to the first grid line, so the squares never jump. */
let gridPhase = 0;

const measureGrid = () => {
  gridPhase = (Number.parseFloat(rootValue('--grid-offset')) || 0) - window.scrollY;
};

const alignGrid = () => {
  const size = Number.parseFloat(rootValue('--grid-size')) || 32;
  const offset = (((gridPhase + window.scrollY) % size) + size) % size;

  root.style.setProperty('--grid-offset', `${offset}px`);
};

const fillPaper = (previousPaper: string) => {
  delete root.dataset.fill;

  if (previousPaper === rootValue('--paper') || window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
    return;
  }

  root.style.setProperty('--previous-paper', previousPaper);
  // Restarts the animation if the previous fill is still running.
  void root.offsetWidth;
  root.dataset.fill = '';
};

const initPageTransitions = () => {
  let from = new URL(location.href);
  let to = from;
  let previousPaper = '';

  document.addEventListener(TRANSITION_AFTER_PREPARATION, () => {
    namePicture(findPicture(from, to));
  });

  document.addEventListener('astro:before-preparation', (event) => {
    const preparation = event as TransitionBeforePreparationEvent;
    const loadFromNetwork = preparation.loader;

    ({ from, to } = preparation);

    preparation.loader = async () => {
      const html = await pages.get(to.pathname);

      if (html) {
        preparation.newDocument = new DOMParser().parseFromString(html, 'text/html');
      } else {
        await loadFromNetwork();
      }
    };
  });

  document.addEventListener(TRANSITION_BEFORE_SWAP, (event) => {
    const swapEvent = event as TransitionBeforeSwapEvent;
    const { newDocument } = swapEvent;

    previousPaper = rootValue('--paper');
    measureGrid();

    swapEvent.swap = () => {
      swapFunctions.deselectScripts(newDocument);
      swapFunctions.swapRootAttributes(newDocument);
      swapFunctions.swapHeadElements(newDocument);

      for (const selector of PERSISTENT_PARTS) {
        const next = newDocument.querySelector(selector);

        if (next) {
          document.querySelector(selector)?.replaceWith(next);
        }
      }
    };

    void swapEvent.viewTransition.finished.finally(() => {
      document
        .querySelectorAll<HTMLElement>(`[style*="${PICTURE_NAME}"]`)
        .forEach((element) => element.style.removeProperty('view-transition-name'));
    });
  });

  document.addEventListener(TRANSITION_AFTER_SWAP, () => {
    alignGrid();
    fillPaper(previousPaper);
    namePicture(findPicture(to, from));
  });

  document.addEventListener('animationend', ({ animationName }) => {
    if (animationName === 'paper-dries') {
      delete root.dataset.fill;
    }
  });

  document.addEventListener(TRANSITION_PAGE_LOAD, () => {
    document.querySelector('meta[name="theme-color"]')?.setAttribute('content', rootValue('--paper'));

    const warmUp = () => {
      const { connection } = navigator as Navigator & { connection?: { saveData?: boolean } };

      loadLinkedPages();

      if (!connection?.saveData) {
        loadPictures();
      }
    };

    if ('requestIdleCallback' in window) {
      window.requestIdleCallback(warmUp);
    } else {
      globalThis.setTimeout(warmUp, 600);
    }
  });
};

export default initPageTransitions;
