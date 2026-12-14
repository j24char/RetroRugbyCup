import type { CommandEnvelope, EventEnvelope } from "../types/bridge";

export type BridgeEventHandler = (event: EventEnvelope) => void;

export class GodotBridge {
  private handlers = new Set<BridgeEventHandler>();

  send(command: CommandEnvelope): void {
    if (typeof globalThis.dispatchEvent === "function") {
      globalThis.dispatchEvent(
        new CustomEvent("godot-command", { detail: command }),
      );
    }
  }

  onEvent(handler: BridgeEventHandler): () => void {
    this.handlers.add(handler);
    return () => this.handlers.delete(handler);
  }

  receiveEvent(event: EventEnvelope): void {
    for (const handler of this.handlers) handler(event);
  }
}

export class NativeGodotBridge extends GodotBridge {}

export class MockGodotBridge extends GodotBridge {
  private timers: ReturnType<typeof setTimeout>[] = [];

  start(): void {
    this.timers.push(
      setTimeout(
        () =>
          this.receiveEvent({
            type: "engine.ready",
            payload: { version: "mock-m0" },
          }),
        0,
      ),
    );
  }

  send(command: CommandEnvelope): void {
    if (command.type === "match.start") {
      this.timers.push(
        setTimeout(
          () =>
            this.receiveEvent({
              type: "match.stats",
              payload: {
                possession: { home: 50, away: 50 },
                territory: { home: 50, away: 50 },
              },
            }),
          0,
        ),
      );
    }
  }

  stop(): void {
    for (const timer of this.timers) clearTimeout(timer);
  }
}
