// ADR 0001: where each platform finds the Godot web export that
// plugins/withGodotWebAssets.js bundles into the app.
export const GODOT_ENGINE_URI = "file:///android_asset/godot/index.html";
export const GODOT_IOS_FOLDER = "godot/";

export function usesGodotEngine(os: string): boolean {
  return os === "android" || os === "ios";
}

// Where the Godot export lives on this platform. iOS's WebView may read only the folder it
// is given, so the whole godot folder is opened for reading.
export function godotSource(
  os: string,
  bundleUri: string,
): { uri: string; readAccess?: string } {
  if (os === "ios") {
    const folder =
      (bundleUri.endsWith("/") ? bundleUri : `${bundleUri}/`) +
      GODOT_IOS_FOLDER;
    return { uri: `${folder}index.html`, readAccess: folder };
  }
  return { uri: GODOT_ENGINE_URI };
}
