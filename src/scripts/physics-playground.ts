import Matter from 'matter-js';

const {
  Bodies,
  Body,
  Composite,
  Engine,
  Runner
} = Matter;

const CANVAS_CLASS = 'physics-playground';
const CLEAR_BUTTON_CLASS = 'physics-clear-button';
const BODY_LABEL = 'paper-object';
const LAYOUT_LABEL = 'layout-collider';
const CLEAR_BUTTON_LABEL = 'clear-button-collider';
const LINE_LABEL = 'drawn-line-collider';
const BOUNDS_LABEL = 'document-boundary';
const DEBUG_QUERY_PARAM = 'physicsDebug';
const FOOTER_SELECTOR = '.site-footer';
const LINE_THICKNESS = 9;
const MIN_LINE_DISTANCE = 7;
const MAX_OBJECTS = 70;
const CLEAR_BUTTON_LAUNCH_THRESHOLD = 7;
const CLEAR_BUTTON_LAUNCH_MULTIPLIER = 0.36;
const CLEAR_BUTTON_MAX_LAUNCH_SPEED = 22;
const CLEAR_BUTTON_CONTACT_BUFFER = 16;
const LAYOUT_COLLIDER_SELECTOR = [
  '.intro-card',
  '.project-card',
  '.paper-panel',
  '.case-card',
  '.case-next',
  '.legal-card',
  '.site-footer'
].join(',');
const BLOCKING_POINTER_SELECTOR = [
  'a',
  'button',
  'input',
  'textarea',
  'select',
  '[role="dialog"]',
  '.intro-card',
  '.project-card',
  '.paper-panel',
  '.case-card',
  '.case-next',
  '.legal-card',
  '.site-footer'
].join(',');

type Point = {
  x: number;
  y: number;
};

type SceneSize = {
  width: number;
  height: number;
};

type PaperObjectRenderData = {
  fill: string;
  seed: number;
};

// One color per project page: the --tint values from styles/themes.css.
const colors = [
  '#e8deee',
  '#d5ebe6',
  '#f1e8c9',
  '#f4dde9',
  '#e5e6ea',
  '#f6dbd6',
  '#d8e5ed'
];

const distanceBetween = (a: Point, b: Point) => Math.hypot(a.x - b.x, a.y - b.y);

const clamp = (value: number, min: number, max: number) => Math.min(Math.max(value, min), max);

const getClientPoint = (event: PointerEvent | MouseEvent): Point => ({
  x: event.clientX,
  y: event.clientY
});

const getDocumentPoint = (event: PointerEvent | MouseEvent): Point => ({
  x: event.clientX + window.scrollX,
  y: event.clientY + window.scrollY
});

const getDocumentSize = (): SceneSize => ({
  width: Math.max(
    document.documentElement.clientWidth,
    document.documentElement.scrollWidth,
    document.body.clientWidth,
    document.body.scrollWidth,
    window.innerWidth
  ),
  height: Math.max(
    document.documentElement.clientHeight,
    document.documentElement.scrollHeight,
    document.body.clientHeight,
    document.body.scrollHeight,
    window.innerHeight
  )
});

const getBodyRenderData = (body: Matter.Body): PaperObjectRenderData => {
  const plugin = body.plugin as Partial<PaperObjectRenderData>;

  return {
    fill: plugin.fill ?? '#ffffff',
    seed: plugin.seed ?? 0
  };
};

const isUsableRect = (rect: DOMRect) => rect.width > 4 && rect.height > 4;

const isColliderElementActive = (element: HTMLElement) => {
  const style = window.getComputedStyle(element);

  return style.display !== 'none' && style.visibility !== 'hidden' && !element.closest('[aria-hidden="true"]');
};

const isBackgroundPoint = (clientPoint: Point) => {
  const element = document.elementFromPoint(clientPoint.x, clientPoint.y);

  if (!element) {
    return false;
  }

  return !element.closest(BLOCKING_POINTER_SELECTOR);
};

const drawSketchLine = (context: CanvasRenderingContext2D, points: Point[], offset = 0) => {
  if (points.length < 2) {
    return;
  }

  context.beginPath();
  context.moveTo(points[0].x + offset, points[0].y - offset);

  for (let index = 1; index < points.length; index += 1) {
    const point = points[index];
    context.lineTo(point.x + offset, point.y - offset);
  }

  context.stroke();
};

const initPhysicsPlayground = () => {
  // Drawing needs a mouse. On touch screens the same gesture scrolls the page.
  const hasMouse = window.matchMedia('(hover: hover) and (pointer: fine)').matches;

  if (!hasMouse || document.querySelector(`.${CANVAS_CLASS}`)) {
    return;
  }

  const searchParams = new URLSearchParams(window.location.search);
  const initialDebugFlag = searchParams.get(DEBUG_QUERY_PARAM);
  let debugEnabled =
    initialDebugFlag !== null &&
    initialDebugFlag !== '0' &&
    initialDebugFlag.toLowerCase() !== 'false';

  const canvas = document.createElement('canvas');
  canvas.className = CANVAS_CLASS;
  canvas.setAttribute('aria-hidden', 'true');
  document.body.append(canvas);

  const context = canvas.getContext('2d');
  const sketchInk = getComputedStyle(document.documentElement).getPropertyValue('--ink').trim() || '#111';

  if (!context) {
    canvas.remove();
    return;
  }

  const engine = Engine.create({
    enableSleeping: false
  });
  const runner = Runner.create();
  const world = engine.world;

  world.gravity.y = 1.05;
  world.gravity.scale = 0.00125;

  let pixelRatio = 1;
  let sceneSize = getDocumentSize();
  let animationFrame = 0;
  let lastColliderSync = 0;
  let boundsBodies: Matter.Body[] = [];
  let layoutBodies: Matter.Body[] = [];
  let clearButtonBody: Matter.Body | null = null;
  const lineBodies: Matter.Body[] = [];
  const paperObjects: Matter.Body[] = [];
  const strokes: Point[][] = [];
  let activeStroke: Point[] | null = null;

  const clearButton = document.createElement('button');
  clearButton.className = CLEAR_BUTTON_CLASS;
  clearButton.type = 'button';
  clearButton.hidden = true;
  clearButton.title = 'Clear canvas';
  clearButton.setAttribute('aria-label', 'Clear canvas');
  clearButton.textContent = 'clear';
  document.body.append(clearButton);

  const footer = document.querySelector<HTMLElement>(FOOTER_SELECTOR);
  const hasClearableCanvasContent = () => lineBodies.length > 0 || paperObjects.length > 0;
  const updateClearButtonVisibility = () => {
    const wasHidden = clearButton.hidden;

    clearButton.hidden = !hasClearableCanvasContent();

    if (clearButton.hidden !== wasHidden) {
      lastColliderSync = 0;
    }
  };
  const updateClearButtonOffset = () => {
    const footerTop = footer?.getBoundingClientRect().top ?? window.innerHeight;
    const footerOverlap = Math.max(0, window.innerHeight - footerTop);

    clearButton.style.setProperty('--physics-clear-footer-offset', `${footerOverlap}px`);
  };
  const resizeCanvas = () => {
    sceneSize = getDocumentSize();
    pixelRatio = Math.min(window.devicePixelRatio || 1, 2);
    canvas.width = Math.round(sceneSize.width * pixelRatio);
    canvas.height = Math.round(sceneSize.height * pixelRatio);
    canvas.style.width = `${sceneSize.width}px`;
    canvas.style.height = `${sceneSize.height}px`;
    context.setTransform(pixelRatio, 0, 0, pixelRatio, 0, 0);
  };

  const replaceBodies = (currentBodies: Matter.Body[], nextBodies: Matter.Body[]) => {
    if (currentBodies.length > 0) {
      Composite.remove(world, currentBodies);
    }

    Composite.add(world, nextBodies);

    return nextBodies;
  };

  const getElementColliderFrame = (element: HTMLElement) => {
    const rect = element.getBoundingClientRect();

    if (!isUsableRect(rect) || !isColliderElementActive(element)) {
      return null;
    }

    return {
      x: rect.left + window.scrollX + rect.width / 2,
      y: rect.top + window.scrollY + rect.height / 2,
      width: rect.width,
      height: rect.height
    };
  };

  const createLayoutBody = (
    frame: { x: number; y: number; width: number; height: number },
    label = LAYOUT_LABEL
  ) =>
    Bodies.rectangle(frame.x, frame.y, frame.width, frame.height, {
      isStatic: true,
      label,
      friction: label === CLEAR_BUTTON_LABEL ? 1 : 0.92,
      restitution: label === CLEAR_BUTTON_LABEL ? 0.28 : 0.04
    });

  const syncClearButtonCollider = (shouldUpdateVelocity = true) => {
    const frame = getElementColliderFrame(clearButton);

    if (!frame) {
      if (clearButtonBody) {
        Composite.remove(world, clearButtonBody);
        clearButtonBody = null;
      }

      applyClearButtonMomentum();
      return;
    }

    if (!clearButtonBody) {
      clearButtonBody = createLayoutBody(frame, CLEAR_BUTTON_LABEL);
      Composite.add(world, clearButtonBody);
      return;
    }

    const width = clearButtonBody.bounds.max.x - clearButtonBody.bounds.min.x;
    const height = clearButtonBody.bounds.max.y - clearButtonBody.bounds.min.y;

    if (Math.abs(width - frame.width) > 0.5 || Math.abs(height - frame.height) > 0.5) {
      Composite.remove(world, clearButtonBody);
      clearButtonBody = createLayoutBody(frame, CLEAR_BUTTON_LABEL);
      Composite.add(world, clearButtonBody);
      applyClearButtonMomentum();
      return;
    }

    Body.setPosition(clearButtonBody, { x: frame.x, y: frame.y }, shouldUpdateVelocity);
    applyClearButtonMomentum();
  };

  const applyClearButtonMomentum = () => {
    if (!clearButtonBody || clearButtonBody.velocity.y > -CLEAR_BUTTON_LAUNCH_THRESHOLD) {
      return;
    }

    const buttonBounds = clearButtonBody.bounds;
    const buttonWidth = buttonBounds.max.x - buttonBounds.min.x;
    const launchSpeed = clamp(
      Math.abs(clearButtonBody.velocity.y) * CLEAR_BUTTON_LAUNCH_MULTIPLIER,
      0,
      CLEAR_BUTTON_MAX_LAUNCH_SPEED
    );

    for (const body of paperObjects) {
      const horizontalOverlap = body.bounds.max.x >= buttonBounds.min.x && body.bounds.min.x <= buttonBounds.max.x;
      const isAboveButton = body.position.y < clearButtonBody.position.y;
      const isTouchingTop =
        body.bounds.max.y >= buttonBounds.min.y - CLEAR_BUTTON_CONTACT_BUFFER &&
        body.bounds.max.y <= buttonBounds.min.y + CLEAR_BUTTON_CONTACT_BUFFER;

      if (!horizontalOverlap || !isAboveButton || !isTouchingTop) {
        continue;
      }

      const edgeBias = clamp((body.position.x - clearButtonBody.position.x) / (buttonWidth / 2), -1, 1);

      Body.setVelocity(body, {
        x: body.velocity.x + edgeBias * launchSpeed * 0.18,
        y: Math.min(body.velocity.y, -launchSpeed)
      });
      Body.setAngularVelocity(body, body.angularVelocity + edgeBias * launchSpeed * 0.018);
    }
  };

  const syncBounds = () => {
    const width = sceneSize.width;
    const height = sceneSize.height;
    const thickness = 96;

    boundsBodies = replaceBodies(boundsBodies, [
      Bodies.rectangle(width / 2, height + thickness / 2, width + thickness * 2, thickness, {
        isStatic: true,
        label: BOUNDS_LABEL,
        friction: 0.85
      }),
      Bodies.rectangle(-thickness / 2, height / 2, thickness, height + thickness * 2, {
        isStatic: true,
        label: BOUNDS_LABEL,
        friction: 0.85
      }),
      Bodies.rectangle(width + thickness / 2, height / 2, thickness, height + thickness * 2, {
        isStatic: true,
        label: BOUNDS_LABEL,
        friction: 0.85
      })
    ]);
  };

  const syncLayoutColliders = () => {
    const nextBodies = Array.from(document.querySelectorAll<HTMLElement>(LAYOUT_COLLIDER_SELECTOR))
      .filter(isColliderElementActive)
      .map(getElementColliderFrame)
      .filter((frame) => frame !== null)
      .map((frame) => createLayoutBody(frame));

    layoutBodies = replaceBodies(layoutBodies, nextBodies);
    syncClearButtonCollider();
    lastColliderSync = performance.now();
  };

  const syncScene = () => {
    resizeCanvas();
    syncBounds();
    syncLayoutColliders();
  };

  const addLineSegment = (from: Point, to: Point) => {
    const length = distanceBetween(from, to);

    if (length < MIN_LINE_DISTANCE) {
      return;
    }

    const center = {
      x: (from.x + to.x) / 2,
      y: (from.y + to.y) / 2
    };
    const angle = Math.atan2(to.y - from.y, to.x - from.x);
    const lineBody = Bodies.rectangle(center.x, center.y, length, LINE_THICKNESS, {
      isStatic: true,
      label: LINE_LABEL,
      friction: 0.96,
      restitution: 0.02
    });

    Body.setAngle(lineBody, angle);
    lineBodies.push(lineBody);
    Composite.add(world, lineBody);
    updateClearButtonVisibility();
  };

  const clearCanvas = () => {
    stopStroke();

    if (lineBodies.length > 0) {
      Composite.remove(world, lineBodies);
      lineBodies.length = 0;
    }

    if (paperObjects.length > 0) {
      Composite.remove(world, paperObjects);
      paperObjects.length = 0;
    }

    strokes.length = 0;
    draw();
    updateClearButtonVisibility();
  };

  /** The page was exchanged underneath the canvas. */
  const handlePageSwap = () => {
    clearCanvas();
    // The old height must not stretch the new page. Measuring can wait for the transition.
    canvas.style.height = '0';
    window.setTimeout(handleResize, 350);
  };

  const startStroke = (point: Point) => {
    activeStroke = [point];
    strokes.push(activeStroke);
    document.documentElement.classList.add('is-physics-drawing');
  };

  const extendStroke = (documentPoint: Point, clientPoint: Point) => {
    if (!activeStroke || !isBackgroundPoint(clientPoint)) {
      return;
    }

    const previousPoint = activeStroke[activeStroke.length - 1];

    if (distanceBetween(previousPoint, documentPoint) < MIN_LINE_DISTANCE) {
      return;
    }

    activeStroke.push(documentPoint);
    addLineSegment(previousPoint, documentPoint);
  };

  const stopStroke = () => {
    activeStroke = null;
    document.documentElement.classList.remove('is-physics-drawing');
  };

  const spawnPaperObject = (point: Point) => {
    const size = 24 + Math.random() * 10;
    const body = Bodies.rectangle(point.x, point.y, size, size, {
      label: BODY_LABEL,
      friction: 0.72,
      frictionAir: 0.012,
      restitution: 0.18,
      density: 0.002
    });

    body.plugin = {
      fill: colors[Math.floor(Math.random() * colors.length)],
      seed: Math.random() * 100
    };

    Body.setVelocity(body, {
      x: (Math.random() - 0.5) * 7,
      y: -4 - Math.random() * 3
    });
    Body.setAngularVelocity(body, (Math.random() - 0.5) * 0.22);

    paperObjects.push(body);
    Composite.add(world, body);
    updateClearButtonVisibility();

    while (paperObjects.length > MAX_OBJECTS) {
      const oldest = paperObjects.shift();

      if (oldest) {
        Composite.remove(world, oldest);
      }
    }
  };

  const drawPaperObject = (body: Matter.Body) => {
    const { fill, seed } = getBodyRenderData(body);
    const vertices = body.vertices;

    context.save();
    context.beginPath();
    context.moveTo(vertices[0].x, vertices[0].y);

    for (let index = 1; index < vertices.length; index += 1) {
      const wobble = Math.sin(seed + index * 1.7) * 0.85;
      context.lineTo(vertices[index].x + wobble, vertices[index].y - wobble);
    }

    context.closePath();
    context.fillStyle = fill;
    context.strokeStyle = '#111';
    context.lineWidth = 1.7;
    context.fill();
    context.stroke();

    const center = body.position;
    const radius = Math.max(3, Math.min(6, body.bounds.max.x - body.bounds.min.x) * 0.12);

    context.fillStyle = '#111';
    context.beginPath();
    context.arc(center.x - radius * 1.3, center.y - radius * 0.2, radius * 0.36, 0, Math.PI * 2);
    context.arc(center.x + radius * 1.3, center.y - radius * 0.2, radius * 0.36, 0, Math.PI * 2);
    context.fill();
    context.restore();
  };

  const drawDebugBody = (body: Matter.Body) => {
    const color =
      body.label === LINE_LABEL
        ? '#0c7c59'
        : body.label === LAYOUT_LABEL
          ? '#d1495b'
          : body.label === BOUNDS_LABEL
            ? '#3772ff'
            : '#111';

    context.save();
    context.lineWidth = body.label === LINE_LABEL ? 2 : 1.5;
    context.strokeStyle = color;
    context.fillStyle = color;

    context.beginPath();
    context.moveTo(body.vertices[0].x, body.vertices[0].y);

    for (let index = 1; index < body.vertices.length; index += 1) {
      context.lineTo(body.vertices[index].x, body.vertices[index].y);
    }

    context.closePath();
    context.stroke();

    context.setLineDash([5, 4]);
    context.globalAlpha = 0.5;
    context.strokeRect(
      body.bounds.min.x,
      body.bounds.min.y,
      body.bounds.max.x - body.bounds.min.x,
      body.bounds.max.y - body.bounds.min.y
    );

    context.setLineDash([]);
    context.globalAlpha = 0.86;
    context.font = '12px "Courier New", Courier, monospace';
    context.fillText(body.label, body.bounds.min.x + 4, body.bounds.min.y + 14);
    context.restore();
  };

  const drawDebugColliders = () => {
    if (!debugEnabled) {
      return;
    }

    for (const body of [...boundsBodies, ...layoutBodies, ...(clearButtonBody ? [clearButtonBody] : []), ...lineBodies, ...paperObjects]) {
      drawDebugBody(body);
    }
  };

  const draw = () => {
    context.clearRect(0, 0, sceneSize.width, sceneSize.height);

    context.save();
    context.lineCap = 'round';
    context.lineJoin = 'round';
    context.strokeStyle = sketchInk;
    context.lineWidth = LINE_THICKNESS;
    context.globalAlpha = 0.9;

    for (const stroke of strokes) {
      drawSketchLine(context, stroke, 0);
      context.globalAlpha = 0.22;
      context.lineWidth = LINE_THICKNESS * 0.56;
      drawSketchLine(context, stroke, 1.3);
      context.globalAlpha = 0.9;
      context.lineWidth = LINE_THICKNESS;
    }

    context.restore();

    for (const body of paperObjects) {
      drawPaperObject(body);
    }

    drawDebugColliders();
  };

  const tick = () => {
    const now = performance.now();

    if (now - lastColliderSync > 420) {
      syncLayoutColliders();
    }

    syncClearButtonCollider();
    draw();
    animationFrame = window.requestAnimationFrame(tick);
  };

  const handlePointerDown = (event: PointerEvent) => {
    // Laptops with a touch screen report a mouse as well.
    if (event.pointerType !== 'mouse') {
      return;
    }

    const clientPoint = getClientPoint(event);

    if (!isBackgroundPoint(clientPoint)) {
      return;
    }

    const documentPoint = getDocumentPoint(event);

    if (event.button === 0) {
      event.preventDefault();
      startStroke(documentPoint);
      return;
    }

    if (event.button === 2) {
      event.preventDefault();
      spawnPaperObject(documentPoint);
    }
  };

  const handlePointerMove = (event: PointerEvent) => {
    if (!activeStroke) {
      return;
    }

    event.preventDefault();
    extendStroke(getDocumentPoint(event), getClientPoint(event));
  };

  const handleContextMenu = (event: MouseEvent) => {
    const point = getClientPoint(event);

    if (isBackgroundPoint(point)) {
      event.preventDefault();
    }
  };

  const handlePointerEnd = () => {
    stopStroke();
  };

  const handleResize = () => {
    syncScene();
    updateClearButtonOffset();
  };

  const handleScroll = () => {
    syncLayoutColliders();
    updateClearButtonOffset();
  };

  const setDebugEnabled = (isEnabled = !debugEnabled) => {
    debugEnabled = isEnabled;
    document.documentElement.classList.toggle('is-physics-debugging', debugEnabled);

    return debugEnabled;
  };

  const cleanup = () => {
    window.cancelAnimationFrame(animationFrame);
    Runner.stop(runner);
    Engine.clear(engine);
    canvas.remove();
    clearButton.remove();

    document.removeEventListener('pointerdown', handlePointerDown);
    document.removeEventListener('pointermove', handlePointerMove);
    document.removeEventListener('pointerup', handlePointerEnd);
    document.removeEventListener('pointercancel', handlePointerEnd);
    document.removeEventListener('contextmenu', handleContextMenu);
    clearButton.removeEventListener('click', clearCanvas);
    document.removeEventListener('astro:after-swap', handlePageSwap);
    window.removeEventListener('resize', handleResize);
    window.removeEventListener('scroll', handleScroll);
    document.documentElement.classList.remove('is-physics-drawing');
    document.documentElement.classList.remove('is-physics-debugging');
    delete (window as Window & { togglePhysicsDebug?: (isEnabled?: boolean) => boolean }).togglePhysicsDebug;
  };

  syncScene();
  updateClearButtonOffset();
  setDebugEnabled(debugEnabled);
  (window as Window & { togglePhysicsDebug?: (isEnabled?: boolean) => boolean }).togglePhysicsDebug = setDebugEnabled;
  Runner.run(runner, engine);
  animationFrame = window.requestAnimationFrame(tick);

  document.addEventListener('pointerdown', handlePointerDown);
  document.addEventListener('pointermove', handlePointerMove, { passive: false });
  document.addEventListener('pointerup', handlePointerEnd);
  document.addEventListener('pointercancel', handlePointerEnd);
  document.addEventListener('contextmenu', handleContextMenu);
  clearButton.addEventListener('click', clearCanvas);
  document.addEventListener('astro:after-swap', handlePageSwap);
  window.addEventListener('resize', handleResize);
  window.addEventListener('scroll', handleScroll, { passive: true });
  window.addEventListener('pagehide', cleanup, { once: true });
};

export default initPhysicsPlayground;
