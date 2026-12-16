import { dotnet } from './_framework/dotnet.js';

const bridge = {
    startedAt: window.performance.now(),
    ready: false,
    exports: null,
    api: null,
    generation: 0,
    syncCalls: 0,
    phaseCalls: 0,
    selfTest: null,
};
globalThis.pixelManaged = bridge;

function toBase64(bytes) {
    let binary = '';
    const chunkSize = 0x8000;
    for (let offset = 0; offset < bytes.length; offset += chunkSize) {
        binary += String.fromCharCode(...bytes.subarray(offset, offset + chunkSize));
    }
    return btoa(binary);
}

function inboundEventsToHex(events) {
    const bytes = new Uint8Array(events.length * 40);
    const view = new DataView(bytes.buffer);
    events.forEach((event, index) => {
        const offset = index * 40;
        view.setBigUint64(offset, BigInt(event.target), true);
        view.setBigUint64(offset + 8, BigInt(event.source ?? 0), true);
        view.setBigUint64(offset + 16, BigInt(event.eventId), true);
        view.setInt32(offset + 24, event.arg ?? 0, true);
        view.setFloat32(offset + 28, event.a ?? 0, true);
        view.setFloat32(offset + 32, event.b ?? 0, true);
    });
    return Array.from(bytes, byte => byte.toString(16).padStart(2, '0')).join('');
}

// The packaged managed page can boot without the Rust engine. Give that
// standalone mode only the direct capabilities used by the smoke behaviours;
// an engine-owned pixelEngineApi is never replaced.
function installStandaloneEngineApi() {
    if (globalThis.pixelEngineApi) return null;

    const transforms = new Map();
    const components = new Map();
    const componentKey = (entity, name) => `${entity.toString()}:${name}`;
    globalThis.pixelEngineApi = {
        transformGetPosition(entity) {
            const value = transforms.get(entity) ?? { x: 0, y: 0 };
            return [0, value.x, value.y];
        },
        transformSetPosition(entity, x, y) {
            transforms.set(entity, { x, y });
            return 0;
        },
        componentGet(entity, name, capacity) {
            const bytes = components.get(componentKey(entity, name));
            return bytes ? [0, 1, ...bytes.slice(0, capacity)] : [0, 0];
        },
        componentFindFirst(name) {
            const suffix = `:${name}`;
            const key = Array.from(components.keys())
                .filter(candidate => candidate.endsWith(suffix))
                .sort()[0];
            if (!key) return [0, 0, 0];
            const entity = BigInt(key.slice(0, -suffix.length));
            return [0, Number(entity >> 32n), Number(entity & 0xffffffffn)];
        },
        componentSet(entity, name, bytes) {
            components.set(componentKey(entity, name), Array.from(bytes));
            return 0;
        },
    };
    return { transforms, components, componentKey };
}

bridge.reload = async (candidateUrl = new URL('./game/GameScripts.dll', import.meta.url)) => {
    const response = await fetch(candidateUrl, { cache: 'no-store' });
    if (!response.ok) throw new Error(`managed candidate fetch failed: ${response.status}`);
    const candidate = toBase64(new Uint8Array(await response.arrayBuffer()));
    bridge.generation = bridge.api.ReloadCandidate(candidate);
    document.documentElement.dataset.pixelManagedGeneration = String(bridge.generation);
    return bridge.generation;
};

globalThis.pixelManagedReady = (async () => {
    const { getAssemblyExports, getConfig, runMain } = await dotnet
        .withDiagnosticTracing(false)
        .create();
    const config = getConfig();
    bridge.exports = await getAssemblyExports(config.mainAssemblyName);
    bridge.api = bridge.exports.PixelEngine.BrowserProbe.BrowserExports;
    // The engine wasm publishes the versions it was built with alongside its
    // vtable shims, so this glue carries no ABI literal of its own to go
    // stale. Absent when the managed runtime boots without the engine (the
    // standalone probe page) — then there is nothing to disagree with.
    const engineApi = globalThis.pixelEngineApi;
    if (engineApi) {
        const managedAbi = bridge.api.AbiVersion();
        if (managedAbi !== engineApi.managedAbiVersion) {
            throw new Error(
                `managed browser ABI mismatch: managed v${managedAbi}, ` +
                `engine v${engineApi.managedAbiVersion}`);
        }
        const engineApiVersion = bridge.api.EngineApiVersion();
        if (engineApiVersion !== engineApi.engineApiVersion) {
            throw new Error(
                `engine api version mismatch: managed v${engineApiVersion}, ` +
                `engine v${engineApi.engineApiVersion}`);
        }
    }
    await runMain();
    await bridge.reload();

    if (new URLSearchParams(window.location.search).has('managed-smoke')) {
        const standalone = installStandaloneEngineApi();
        const generationBefore = bridge.generation;
        if (standalone) {
            const probeEntity = 4_294_967_300;
            const entityKey = BigInt(probeEntity);
            bridge.api.SyncScripts(JSON.stringify([{
                entity: probeEntity,
                script: 'scripted-mover',
                fields: { speed: 2 },
            }, {
                entity: probeEntity,
                script: 'inventory-core-probe',
                fields: {},
            }, {
                entity: probeEntity,
                script: 'ecb-despawn-probe',
                fields: {},
            }, {
                entity: probeEntity,
                script: 'inbound-probe',
                fields: {},
            }]));

            const eventId = 0x1020304050607080n;
            const sourceEntity = probeEntity + 10;
            const inbound = [{
                target: probeEntity,
                source: sourceEntity,
                eventId,
                arg: 17,
                a: 1.25,
                b: -2.5,
            }, {
                target: probeEntity + 1,
                eventId,
            }];
            const beforeResult = JSON.parse(bridge.api.Tick(
                0, 0.5, inboundEventsToHex(inbound), inbound.length));
            const beforeReload = standalone.transforms.get(entityKey);
            const wallet = standalone.components.get(
                standalone.componentKey(entityKey, 'Wallet'));
            const inboundEcho = standalone.components.get(
                standalone.componentKey(entityKey, 'InboundEcho'));
            const inboundEchoView = inboundEcho
                ? new DataView(Uint8Array.from(inboundEcho).buffer)
                : null;
            await bridge.reload();
            const afterResult = JSON.parse(bridge.api.Tick(0, 0.5, '', 0));
            const afterReload = standalone.transforms.get(entityKey);

            const commandsBefore = beforeResult.commands;
            const commandsAfter = afterResult.commands;
            if (beforeReload?.x !== 1 || beforeReload?.y !== 1 ||
                afterReload?.x !== 2 || afterReload?.y !== 3 ||
                wallet?.[0] !== 21 ||
                inboundEchoView?.getBigUint64(0, true) !== eventId ||
                inboundEchoView?.getBigUint64(8, true) !== BigInt(sourceEntity) ||
                inboundEchoView?.getInt32(16, true) !== 17 ||
                inboundEchoView?.getFloat32(20, true) !== 1.25 ||
                inboundEchoView?.getFloat32(24, true) !== -2.5 ||
                inboundEchoView?.getInt32(28, true) !== 1 ||
                beforeResult.inbound_dropped !== 1 ||
                afterResult.inbound_dropped !== 0 ||
                commandsBefore?.count !== 1 || !commandsBefore?.out ||
                commandsAfter?.count !== 1 || !commandsAfter?.out ||
                bridge.generation !== generationBefore + 1) {
                throw new Error(`managed browser self-test failed: ${JSON.stringify({
                    beforeReload,
                    afterReload,
                    wallet,
                    inboundEcho,
                    commandsBefore,
                    commandsAfter,
                    generation: bridge.generation,
                })}`);
            }
            bridge.selfTest = {
                passed: true,
                mode: 'standalone-lifecycle',
                generation: bridge.generation,
                beforeReload,
                afterReload,
                commandCount: commandsAfter.count,
                inventoryScenarios: wallet[0],
                inboundDropped: beforeResult.inbound_dropped,
            };
        } else {
            // On the full engine page, do not fabricate entities or replace its
            // API. The host-only branch still proves collectible reload, schema
            // discovery and an empty v11 phase round trip.
            bridge.api.SyncScripts('[]');
            const schemaBefore = bridge.api.SchemaJson();
            const beforeResult = JSON.parse(bridge.api.Tick(0, 0.5, '', 0));
            await bridge.reload();
            const afterResult = JSON.parse(bridge.api.Tick(0, 0.5, '', 0));
            const schemaAfter = bridge.api.SchemaJson();
            if (schemaBefore !== schemaAfter ||
                beforeResult.commands?.count !== 0 ||
                afterResult.commands?.count !== 0 ||
                bridge.generation !== generationBefore + 1) {
                throw new Error('managed browser host reload smoke failed');
            }
            bridge.selfTest = {
                passed: true,
                mode: 'engine-host-reload',
                generation: bridge.generation,
                commandCount: 0,
            };
        }
        document.documentElement.dataset.pixelManagedSelfTest = JSON.stringify(bridge.selfTest);
    }
    bridge.startupMs = window.performance.now() - bridge.startedAt;
    bridge.ready = true;
    document.documentElement.dataset.pixelManagedStartupMs = String(bridge.startupMs);
    document.documentElement.dataset.pixelManagedReady = 'true';
    globalThis.dispatchEvent(new CustomEvent('pixel-managed-ready'));
    return bridge;
})().catch(error => {
    bridge.error = String(error?.stack ?? error);
    document.documentElement.dataset.pixelManagedError = bridge.error;
    console.error('PixelEngine managed browser runtime failed', error);
    return bridge;
});

globalThis.pixelManagedIsReady = () => bridge.ready === true;
globalThis.pixelManagedGeneration = () => bridge.generation;
globalThis.pixelManagedSchema = () => bridge.api.SchemaJson();
globalThis.pixelManagedSync = recordsJson => {
    bridge.syncCalls += 1;
    document.documentElement.dataset.pixelManagedSyncCalls = String(bridge.syncCalls);
    return bridge.api.SyncScripts(recordsJson);
};
globalThis.pixelManagedSetComponentIds = idsJson =>
    bridge.api.SetComponentIds(idsJson);
globalThis.pixelManagedTick = (phase, deltaTime, inboundHex, inboundCount, eventsHex, eventsCount) => {
    bridge.phaseCalls += 1;
    document.documentElement.dataset.pixelManagedPhaseCalls = String(bridge.phaseCalls);
    return bridge.api.Tick(phase, deltaTime, inboundHex, inboundCount, eventsHex, eventsCount);
};
