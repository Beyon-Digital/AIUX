// Monorepo-aware Metro config: watch the workspace root so the linked
// @beyond-digital/aiux-expo / @beyond-digital/aiux-core sources resolve.
const { getDefaultConfig } = require("expo/metro-config");
const path = require("path");

const projectRoot = __dirname;
const workspaceRoot = path.resolve(projectRoot, "../..");

const config = getDefaultConfig(projectRoot);

config.watchFolders = [workspaceRoot];
config.resolver.nodeModulesPaths = [
  path.resolve(projectRoot, "node_modules"),
  path.resolve(workspaceRoot, "node_modules"),
];

// The web session runs in the wasm core, loaded as an asset.
config.resolver.assetExts.push("wasm");

module.exports = config;
