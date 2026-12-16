(function () {
    // Art pixels cover several screen pixels, so a large or dense display is
    // rendered at a whole fraction of its size and scaled back up. The engine
    // and the shell both size the canvas from devicePixelRatio.
    const MAX_WIDTH = 1920;
    const MAX_HEIGHT = 1200;
    const LEAN_WIDTH = 960;
    const LEAN_HEIGHT = 540;
    const screenRatio = Object.getOwnPropertyDescriptor(window, "devicePixelRatio").get;
    let lean = false;
    function divisor() {
        const ratio = screenRatio.call(window) || 1;
        const width = innerWidth * ratio;
        const height = innerHeight * ratio;
        const smallest = Math.min(width / LEAN_WIDTH, height / LEAN_HEIGHT);
        // The interface needs this much room, so a small view is shrunk.
        if (lean || smallest < 1) return smallest;
        const wanted = Math.max(1, Math.ceil(width / MAX_WIDTH), Math.ceil(height / MAX_HEIGHT));
        return Math.min(wanted, Math.floor(smallest));
    }
    Object.defineProperty(window, "devicePixelRatio", {
        configurable: true,
        get: () => (screenRatio.call(window) || 1) / divisor(),
    });
    // Reports the size in real screen pixels, which is no longer the one drawn.
    if (window.ResizeObserverEntry) delete ResizeObserverEntry.prototype.devicePixelContentBoxSize;

    // Uneven art pixels look worse than slightly soft ones.
    function matchScaling() {
        document.documentElement.classList.toggle("demo-soft", divisor() % 1 !== 0);
    }
    addEventListener("resize", matchScaling);
    matchScaling();

    // The player's own choices win; these are what a first visit starts with.
    const SETTINGS = "pixel_game.settings";
    try {
        if (!localStorage.getItem(SETTINGS)) {
            localStorage.setItem(
                SETTINGS,
                JSON.stringify({ master: 0.5, music: 0.5, sound: 0.5, rc_lighting: true, view_scale: 8 })
            );
        }
    } catch {
        // Storage is blocked: the engine's defaults apply.
    }

    // Draws at the smallest size when the machine cannot keep up, before the
    // game itself simplifies the dynamic light.
    function watchFrameRate() {
        let last = 0;
        let times = [];
        function frame(now) {
            const time = now - last;
            last = now;
            if (document.hidden || time > 500) times = [];
            else times.push(time);
            if (times.length < 120) return requestAnimationFrame(frame);
            times.sort((a, b) => a - b);
            const slow = times[60] > 24;
            times = [];
            if (slow) {
                lean = true;
                // The engine measures its canvas when the element changes
                // size, which the first class brings about.
                document.documentElement.classList.add("demo-lean");
                matchScaling();
            } else setTimeout(() => requestAnimationFrame(frame), 5000);
        }
        requestAnimationFrame(frame);
    }

    const text = {
        title: "Loading PixelEngine",
        wait: "The first visit takes a moment.",
        touch: "This demo needs a keyboard and a mouse.",
    };

    function element(tag, className, content) {
        const node = document.createElement(tag);
        if (className) node.className = className;
        if (content) node.textContent = content;
        return node;
    }

    // The ground keeps arriving for a moment after the world is ready.
    function whenSmooth(done) {
        const started = performance.now();
        let last = started;
        let smooth = 0;
        requestAnimationFrame(function frame(now) {
            smooth = now - last < 50 ? smooth + 1 : 0;
            last = now;
            if (smooth >= 45 || now - started > 6000) done();
            else requestAnimationFrame(frame);
        });
    }

    function install() {
        document.documentElement.lang = "en";
        const container = document.querySelector(".canvas-container");
        const canvas = document.getElementById("canvas");
        if (!container || !canvas || !navigator.gpu) return;

        const loading = element("div", "demo-loading");
        loading.setAttribute("role", "status");
        const touchOnly = !matchMedia("(any-pointer: fine)").matches;
        const walker = element("div", "demo-walker");
        walker.append(element("div"));
        loading.append(walker, element("strong", "", text.title), element("span", "", touchOnly ? text.touch : text.wait));

        container.append(loading);

        // The engine sets this once the terrain stands.
        const timer = setInterval(() => {
            if (document.getElementById("startup-error")) loading.hidden = true;
            if (!window.pixelEngineWorldReady) return;
            clearInterval(timer);
            whenSmooth(() => {
                loading.hidden = true;
                canvas.focus({ preventScroll: true });
                setTimeout(watchFrameRate, 4000);
            });
        }, 100);

        // The game uses the right button, and Tab must not leave it.
        canvas.addEventListener("contextmenu", (event) => event.preventDefault());
    }

    if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", install, { once: true });
    else install();
})();
