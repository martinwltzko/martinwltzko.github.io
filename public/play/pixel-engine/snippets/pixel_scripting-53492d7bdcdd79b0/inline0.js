
        export function pe_managed_ready() {
            return globalThis.pixelManagedIsReady?.() === true;
        }
        export function pe_managed_schema() {
            return globalThis.pixelManagedSchema?.() ?? "";
        }
        export function pe_managed_generation() {
            return globalThis.pixelManagedGeneration?.() ?? 0;
        }
        export function pe_managed_sync(records) {
            globalThis.pixelManagedSync(records);
        }
        export function pe_managed_tick(phase, deltaTime, inboundHex, inboundCount, eventsHex, eventsCount) {
            return globalThis.pixelManagedTick(phase, deltaTime, inboundHex, inboundCount, eventsHex, eventsCount);
        }
        export function pe_managed_set_component_ids(ids) {
            globalThis.pixelManagedSetComponentIds?.(ids);
        }
    