const path = require('path');
const {getDefaultConfig, mergeConfig} = require('@react-native/metro-config');

// axivux-ble is linked from ../../react-native, outside this project's root.
const moduleRoot = path.resolve(__dirname, '../../react-native');

/**
 * @type {import('metro-config').MetroConfig}
 */
const config = {
  // Metro only watches the project root by default, so edits to the module would not
  // trigger a reload without this.
  watchFolders: [moduleRoot],
  resolver: {
    // The module's own source imports `react-native`, and Metro resolves that by walking
    // up from the file's real path — ../../react-native has no node_modules of its own, so
    // the import fails. Point the peer dependencies at this app's copies.
    extraNodeModules: {
      'react-native': path.resolve(__dirname, 'node_modules/react-native'),
      react: path.resolve(__dirname, 'node_modules/react'),
    },
  },
};

module.exports = mergeConfig(getDefaultConfig(__dirname), config);
