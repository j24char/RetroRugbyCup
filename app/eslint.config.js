/* eslint-disable @typescript-eslint/no-require-imports */
const tseslint = require("typescript-eslint");

module.exports = tseslint.config(
  ...tseslint.configs.recommended,
  {
    ignores: ["node_modules/**", ".expo/**", "android/**", "ios/**", "assets/godot/**"],
  },
);
