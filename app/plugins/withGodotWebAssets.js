/* eslint-disable @typescript-eslint/no-require-imports */
// Expo config plugin (ADR 0001): bundles the Godot web export (app/assets/godot, made by
// `godot --headless --path godot --export-release Web`) into the native apps. Runs on every
// prebuild, including EAS builds.
// - Android: copied into the assets, opened as file:///android_asset/godot/index.html.
// - iOS: copied next to the app sources and added to the Xcode project as a folder reference,
//   so the app bundle holds <App>.app/godot/index.html (opened from Paths.bundle).
const fs = require("fs");
const path = require("path");
const {
  IOSConfig,
  withDangerousMod,
  withXcodeProject,
} = require("expo/config-plugins");

const SOURCE_DIR = path.join("assets", "godot");
const ANDROID_TARGET_DIR = path.join("app", "src", "main", "assets", "godot");
const IOS_FOLDER_NAME = "godot";

function copyDirectory(from, to) {
  fs.mkdirSync(to, { recursive: true });
  for (const entry of fs.readdirSync(from, { withFileTypes: true })) {
    const source = path.join(from, entry.name);
    const target = path.join(to, entry.name);
    if (entry.isDirectory()) {
      copyDirectory(source, target);
    } else {
      fs.copyFileSync(source, target);
    }
  }
}

function exportSource(projectRoot) {
  const source = path.join(projectRoot, SOURCE_DIR);
  if (!fs.existsSync(path.join(source, "index.html"))) {
    throw new Error(
      "Godot web export missing: run `godot --headless --path godot --export-release Web` first (see AGENTS.md).",
    );
  }
  return source;
}

function copyInto(target, source) {
  fs.rmSync(target, { recursive: true, force: true });
  copyDirectory(source, target);
}

function withAndroidGodot(config) {
  return withDangerousMod(config, [
    "android",
    async (modConfig) => {
      const { projectRoot, platformProjectRoot } = modConfig.modRequest;
      copyInto(
        path.join(platformProjectRoot, ANDROID_TARGET_DIR),
        exportSource(projectRoot),
      );
      return modConfig;
    },
  ]);
}

function withIosGodotFiles(config) {
  return withDangerousMod(config, [
    "ios",
    async (modConfig) => {
      const { projectRoot, platformProjectRoot, projectName } =
        modConfig.modRequest;
      copyInto(
        path.join(platformProjectRoot, projectName, IOS_FOLDER_NAME),
        exportSource(projectRoot),
      );
      return modConfig;
    },
  ]);
}

// Adds ios/<App>/godot to the app target's Copy Bundle Resources as a folder reference (blue
// folder), so the folder and everything in it is copied into the .app as is.
function withIosGodotReference(config) {
  return withXcodeProject(config, (modConfig) => {
    const project = modConfig.modResults;
    const projectName = modConfig.modRequest.projectName;
    const filepath = `${projectName}/${IOS_FOLDER_NAME}`;
    if (!project.hasFile(filepath)) {
      IOSConfig.XcodeUtils.addResourceFileToGroup({
        filepath,
        groupName: projectName,
        isBuildFile: true,
        project,
      });
    }
    const fileRefs = project.pbxFileReferenceSection();
    for (const key of Object.keys(fileRefs)) {
      const ref = fileRefs[key];
      const names = [ref.name, ref.path].map((value) =>
        typeof value === "string" ? value.replace(/"/g, "") : "",
      );
      if (
        typeof ref === "object" &&
        (names.includes(IOS_FOLDER_NAME) || names.includes(filepath))
      ) {
        // A folder reference: no encoding or explicit type, unlike a single file.
        ref.lastKnownFileType = "folder";
        delete ref.fileEncoding;
        delete ref.explicitFileType;
        delete ref.includeInIndex;
      }
    }
    return modConfig;
  });
}

module.exports = function withGodotWebAssets(config) {
  return withIosGodotReference(withIosGodotFiles(withAndroidGodot(config)));
};
