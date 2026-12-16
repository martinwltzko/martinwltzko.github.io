(function () {
    document.documentElement.dataset.pixelEngineShell = "loaded";

    function formatError(value) {
        if (value && value.message) {
            return value.message;
        }
        return String(value || "Unknown error");
    }

    function shouldIgnoreError(value) {
        return formatError(value).includes("Using exceptions for control flow");
    }

    // Once the missing-WebGPU message is up, later (cryptic) startup errors
    // from the failed engine boot must not replace it.
    let webGpuMissingShown = false;

    window.pixelEngineShowStartupError = function (message) {
        if (webGpuMissingShown || shouldIgnoreError(message)) {
            return;
        }

        const text = formatError(message);
        console.error("PixelEngine startup error:", text);

        let overlay = document.getElementById("startup-error");
        if (!overlay) {
            overlay = document.createElement("div");
            overlay.id = "startup-error";
            overlay.className = "startup-error";

            const container = document.querySelector(".canvas-container") || document.body;
            container.appendChild(overlay);
        }

        overlay.replaceChildren();

        const title = document.createElement("p");
        title.className = "startup-error-title";
        title.textContent = "Startup failed";
        overlay.appendChild(title);

        const body = document.createElement("p");
        body.className = "startup-error-body";
        body.textContent = text;
        overlay.appendChild(body);
    };

    window.addEventListener("error", (event) => {
        if (shouldIgnoreError(event.error || event.message)) {
            event.preventDefault();
            return;
        }
        window.pixelEngineShowStartupError(event.error || event.message);
    });

    window.addEventListener("unhandledrejection", (event) => {
        if (shouldIgnoreError(event.reason)) {
            event.preventDefault();
            return;
        }
        window.pixelEngineShowStartupError(event.reason);
    });

    function checkWebGpuSupport() {
        if (navigator.gpu) {
            return;
        }
        window.pixelEngineShowStartupError(
            "This game requires WebGPU (Chrome/Edge 113+, Safari 26+, Firefox 141+)."
        );
        webGpuMissingShown = true;
    }

    function installCanvasShell() {
        checkWebGpuSupport();

        const canvas = document.getElementById("canvas");
        const fsBtn = document.getElementById("fsBtn");

        if (!canvas || !fsBtn) {
            return;
        }

        function focusCanvas() {
            canvas.focus({ preventScroll: true });
        }

        function syncCanvasBackingSize() {
            const rect = canvas.getBoundingClientRect();
            const dpr = window.devicePixelRatio || 1;
            const width = Math.max(1, Math.round(rect.width * dpr));
            const height = Math.max(1, Math.round(rect.height * dpr));

            if (canvas.width !== width || canvas.height !== height) {
                canvas.width = width;
                canvas.height = height;
            }
        }

        let forwardingResize = false;

        function notifyResize({ focus = true, forward = true } = {}) {
            syncCanvasBackingSize();

            if (forward) {
                forwardingResize = true;
                window.dispatchEvent(new Event("resize"));
                queueMicrotask(() => {
                    forwardingResize = false;
                });
            }

            if (focus) {
                focusCanvas();
            }
        }

        async function toggleFullscreen() {
            try {
                if (!document.fullscreenElement) {
                    await canvas.requestFullscreen();
                } else {
                    await document.exitFullscreen();
                }

                requestAnimationFrame(notifyResize);
                setTimeout(notifyResize, 100);
                setTimeout(notifyResize, 300);
            } catch (error) {
                console.warn("Fullscreen error:", error);
            }
        }

        fsBtn.addEventListener("click", toggleFullscreen);
        canvas.addEventListener("pointerdown", focusCanvas);
        canvas.addEventListener("click", focusCanvas);

        window.addEventListener("resize", () => {
            if (forwardingResize) {
                return;
            }
            requestAnimationFrame(() => notifyResize({ focus: false }));
        });

        document.addEventListener("fullscreenchange", () => {
            requestAnimationFrame(notifyResize);
            setTimeout(notifyResize, 100);
            setTimeout(notifyResize, 300);
        });

        focusCanvas();
        notifyResize();
    }

    if (document.readyState === "loading") {
        document.addEventListener("DOMContentLoaded", installCanvasShell, { once: true });
    } else {
        installCanvasShell();
    }
})();
