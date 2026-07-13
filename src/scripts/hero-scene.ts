import * as THREE from 'three';

const createSignTexture = () => {
  const canvas = document.createElement('canvas');
  canvas.width = 1024;
  canvas.height = 256;

  const context = canvas.getContext('2d');

  if (!context) {
    return null;
  }

  context.fillStyle = '#11161c';
  context.fillRect(0, 0, canvas.width, canvas.height);

  const stripeWidth = 64;

  for (let x = -canvas.height; x < canvas.width + canvas.height; x += stripeWidth) {
    context.fillStyle = '#f4b93d';
    context.beginPath();
    context.moveTo(x, 0);
    context.lineTo(x + stripeWidth * 0.6, 0);
    context.lineTo(x + stripeWidth * 1.6, canvas.height);
    context.lineTo(x + stripeWidth, canvas.height);
    context.closePath();
    context.fill();
  }

  context.fillStyle = '#121820';
  context.fillRect(18, 18, canvas.width - 36, canvas.height - 36);

  context.font = '700 82px "Chakra Petch", sans-serif';
  context.fillStyle = '#f6c452';
  context.textAlign = 'center';
  context.textBaseline = 'middle';
  context.fillText('PORTFOLIO IN PROGRESS', canvas.width / 2, canvas.height / 2);

  return new THREE.CanvasTexture(canvas);
};

const createCone = () => {
  const group = new THREE.Group();

  const base = new THREE.Mesh(
    new THREE.CylinderGeometry(0.32, 0.4, 0.08, 20),
    new THREE.MeshStandardMaterial({ color: '#21262f', roughness: 0.9, metalness: 0.05 })
  );
  base.position.y = 0.04;

  const cone = new THREE.Mesh(
    new THREE.ConeGeometry(0.18, 0.62, 18),
    new THREE.MeshStandardMaterial({ color: '#e69b19', roughness: 0.65, metalness: 0.08 })
  );
  cone.position.y = 0.39;

  const stripe = new THREE.Mesh(
    new THREE.CylinderGeometry(0.192, 0.152, 0.08, 18, 1, true),
    new THREE.MeshStandardMaterial({ color: '#f5f5f5', side: THREE.DoubleSide, roughness: 0.35 })
  );
  stripe.position.y = 0.35;

  group.add(base);
  group.add(cone);
  group.add(stripe);

  return group;
};

const initHeroScene = () => {
  const canvas = document.querySelector<HTMLCanvasElement>('[data-hero-canvas]');

  if (!canvas || canvas.dataset.initialized === 'true') {
    return;
  }

  canvas.dataset.initialized = 'true';

  const renderer = new THREE.WebGLRenderer({
    canvas,
    antialias: true,
    alpha: false
  });

  renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
  renderer.outputColorSpace = THREE.SRGBColorSpace;
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFSoftShadowMap;

  const scene = new THREE.Scene();
  scene.background = new THREE.Color('#0e141b');
  scene.fog = new THREE.Fog('#0e141b', 10, 32);

  const camera = new THREE.PerspectiveCamera(48, 1, 0.1, 100);
  camera.position.set(6, 4.4, 8);
  camera.lookAt(0, 1.8, 0);

  const ambient = new THREE.AmbientLight('#6e7f92', 0.7);
  scene.add(ambient);

  const mainLight = new THREE.DirectionalLight('#ffd98a', 1.6);
  mainLight.position.set(6, 12, 5);
  mainLight.castShadow = true;
  mainLight.shadow.mapSize.set(1024, 1024);
  scene.add(mainLight);

  const fillLight = new THREE.PointLight('#5e91c2', 0.75, 30);
  fillLight.position.set(-6, 3, -4);
  scene.add(fillLight);

  const ground = new THREE.Mesh(
    new THREE.PlaneGeometry(42, 42),
    new THREE.MeshStandardMaterial({ color: '#1b252f', roughness: 0.95, metalness: 0.03 })
  );
  ground.rotation.x = -Math.PI / 2;
  ground.receiveShadow = true;
  scene.add(ground);

  const crane = new THREE.Group();
  scene.add(crane);

  const tower = new THREE.Mesh(
    new THREE.BoxGeometry(0.65, 5.2, 0.65),
    new THREE.MeshStandardMaterial({ color: '#f1b433', roughness: 0.55, metalness: 0.2 })
  );
  tower.position.y = 2.6;
  tower.castShadow = true;
  crane.add(tower);

  const cabin = new THREE.Mesh(
    new THREE.BoxGeometry(0.95, 0.65, 0.85),
    new THREE.MeshStandardMaterial({ color: '#2b333d', roughness: 0.5, metalness: 0.25 })
  );
  cabin.position.set(0, 5.4, 0.06);
  cabin.castShadow = true;
  crane.add(cabin);

  const jib = new THREE.Mesh(
    new THREE.BoxGeometry(6.2, 0.28, 0.28),
    new THREE.MeshStandardMaterial({ color: '#f4bd42', roughness: 0.55, metalness: 0.2 })
  );
  jib.position.set(3.1, 5.45, 0);
  jib.castShadow = true;
  crane.add(jib);

  const counterJib = new THREE.Mesh(
    new THREE.BoxGeometry(2.6, 0.24, 0.24),
    new THREE.MeshStandardMaterial({ color: '#db9d20', roughness: 0.55, metalness: 0.2 })
  );
  counterJib.position.set(-1.3, 5.45, 0);
  counterJib.castShadow = true;
  crane.add(counterJib);

  const counterWeight = new THREE.Mesh(
    new THREE.BoxGeometry(0.85, 0.65, 0.75),
    new THREE.MeshStandardMaterial({ color: '#36414f', roughness: 0.7, metalness: 0.1 })
  );
  counterWeight.position.set(-2.4, 5.2, 0);
  counterWeight.castShadow = true;
  crane.add(counterWeight);

  const trolley = new THREE.Group();
  trolley.position.set(2.8, 5.45, 0);
  crane.add(trolley);

  const pulley = new THREE.Mesh(
    new THREE.BoxGeometry(0.28, 0.28, 0.28),
    new THREE.MeshStandardMaterial({ color: '#2f3944', roughness: 0.52, metalness: 0.32 })
  );
  pulley.castShadow = true;
  trolley.add(pulley);

  const cable = new THREE.Mesh(
    new THREE.CylinderGeometry(0.03, 0.03, 2.45, 10),
    new THREE.MeshStandardMaterial({ color: '#11161d', roughness: 0.35, metalness: 0.25 })
  );
  cable.position.y = -1.25;
  trolley.add(cable);

  const hook = new THREE.Mesh(
    new THREE.TorusGeometry(0.16, 0.05, 14, 24, Math.PI * 1.6),
    new THREE.MeshStandardMaterial({ color: '#272f3a', roughness: 0.4, metalness: 0.3 })
  );
  hook.rotation.x = Math.PI / 2;
  hook.position.y = -2.45;
  hook.castShadow = true;
  trolley.add(hook);

  const signTexture = createSignTexture();
  const signMaterial = new THREE.MeshBasicMaterial({ color: '#f6c452', map: signTexture ?? undefined });
  const sign = new THREE.Mesh(new THREE.PlaneGeometry(5.1, 1.35), signMaterial);
  sign.position.set(0, 2, -5.3);
  scene.add(sign);

  const conePositions = [
    [-1.8, 2.6],
    [-0.5, 2.5],
    [1.1, 2.65],
    [2.4, 2.55],
    [3.5, 2.35],
    [-2.3, 0.6],
    [2.8, 0.3],
    [1.2, -1.6],
    [-1.5, -1.2]
  ];

  for (const [x, z] of conePositions) {
    const cone = createCone();
    cone.position.set(x, 0, z);
    cone.rotation.y = Math.random() * Math.PI * 2;
    cone.castShadow = true;
    scene.add(cone);
  }

  const crateMaterial = new THREE.MeshStandardMaterial({ color: '#566273', roughness: 0.85, metalness: 0.1 });

  const crateA = new THREE.Mesh(new THREE.BoxGeometry(1.1, 1.1, 1.1), crateMaterial);
  crateA.position.set(-2.9, 0.55, -2.3);
  crateA.castShadow = true;
  scene.add(crateA);

  const crateB = new THREE.Mesh(new THREE.BoxGeometry(1.4, 0.8, 0.8), crateMaterial);
  crateB.position.set(-1.9, 0.4, -2.25);
  crateB.castShadow = true;
  scene.add(crateB);

  const crateC = new THREE.Mesh(new THREE.BoxGeometry(0.95, 0.95, 0.95), crateMaterial);
  crateC.position.set(3.1, 0.48, -2.05);
  crateC.castShadow = true;
  scene.add(crateC);

  const pointer = new THREE.Vector2();

  const onPointerMove = (event: PointerEvent) => {
    const rect = canvas.getBoundingClientRect();
    pointer.x = ((event.clientX - rect.left) / rect.width) * 2 - 1;
    pointer.y = -(((event.clientY - rect.top) / rect.height) * 2 - 1);
  };

  const resize = () => {
    const parent = canvas.parentElement;

    if (!parent) {
      return;
    }

    const width = parent.clientWidth;
    const height = parent.clientHeight;

    renderer.setSize(width, height, false);
    camera.aspect = width / height;
    camera.updateProjectionMatrix();
  };

  resize();

  const reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  let frame = 0;
  const clock = new THREE.Clock();

  const render = () => {
    const t = clock.getElapsedTime();

    const trolleySlide = 2.7 + Math.sin(t * 0.8) * 1.35;
    trolley.position.x = trolleySlide;
    trolley.position.z = Math.cos(t * 1.1) * 0.12;
    hook.rotation.z = Math.sin(t * 1.75) * 0.25;

    crane.rotation.y = pointer.x * 0.25;
    crateA.rotation.y = t * 0.18;
    crateB.rotation.y = -t * 0.22;
    crateC.rotation.y = t * 0.16;

    camera.position.x = 6 + pointer.x * 0.5;
    camera.position.y = 4.4 + pointer.y * 0.2;
    camera.lookAt(0, 1.7, 0);

    renderer.render(scene, camera);
  };

  const animate = () => {
    render();
    frame = window.requestAnimationFrame(animate);
  };

  if (reducedMotion) {
    render();
  } else {
    frame = window.requestAnimationFrame(animate);
  }

  window.addEventListener('resize', resize);
  window.addEventListener('pointermove', onPointerMove, { passive: true });

  const cleanup = () => {
    window.cancelAnimationFrame(frame);
    window.removeEventListener('resize', resize);
    window.removeEventListener('pointermove', onPointerMove);

    signTexture?.dispose();

    scene.traverse((object) => {
      const mesh = object as THREE.Mesh;

      if (!mesh.geometry || !mesh.material) {
        return;
      }

      mesh.geometry.dispose();

      if (Array.isArray(mesh.material)) {
        for (const material of mesh.material) {
          material.dispose();
        }
      } else {
        mesh.material.dispose();
      }
    });

    renderer.dispose();
  };

  window.addEventListener('pagehide', cleanup, { once: true });
};

export default initHeroScene;
