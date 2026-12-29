import { GODOT_ENGINE_URI, godotSource, usesGodotEngine } from "./engineSource";

// ADR 0001: where each platform finds the bundled Godot export.
describe("godotSource", () => {
  it("runs the real engine on Android and iOS only", () => {
    expect(usesGodotEngine("android")).toBe(true);
    expect(usesGodotEngine("ios")).toBe(true);
    expect(usesGodotEngine("web")).toBe(false);
  });

  it("opens the Android asset on Android", () => {
    expect(godotSource("android", "")).toEqual({ uri: GODOT_ENGINE_URI });
  });

  it("opens the app bundle's godot folder on iOS and allows reading all of it", () => {
    const bundle =
      "file:///var/containers/Bundle/Application/X/RetroRugbyCup.app/";
    expect(godotSource("ios", bundle)).toEqual({
      uri: `${bundle}godot/index.html`,
      readAccess: `${bundle}godot/`,
    });
    expect(godotSource("ios", bundle.slice(0, -1)).uri).toBe(
      `${bundle}godot/index.html`,
    );
  });
});
