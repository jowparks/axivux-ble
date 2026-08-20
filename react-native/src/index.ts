import { NativeModules, Platform } from 'react-native';

const LINKING_ERROR =
  `The package 'axivux-ble' doesn't seem to be linked. Make sure:\n\n` +
  Platform.select({ ios: "- You have run 'pod install'\n", default: '' }) +
  '- You rebuilt the app after installing the package\n' +
  '- You are not using Expo Go\n';

type Native = {
  isSupported(): Promise<boolean>;
  send(index: number, durationMs: number): Promise<boolean>;
  sendRaw(command: string, checksum: string, durationMs: number): Promise<boolean>;
  hold(index: number, intervalMs: number): Promise<boolean>;
  stop(): Promise<boolean>;
  setConstants(head: string[], tail: string[], commands: string[][]): Promise<boolean>;
  getConstants(): Promise<{ head: string[]; tail: string[]; commands: string[][] }>;
};

const AxivuxBle: Native = NativeModules.AxivuxBle
  ? NativeModules.AxivuxBle
  : new Proxy({} as Native, {
      get() {
        throw new Error(LINKING_ERROR);
      },
    });

/**
 * The 10 commands captured from the vendor app, as (command, checksum) UUID pairs.
 *
 * These are UNLABELLED — index 0-9 correspond to the device's 9 vibration modes plus
 * off, but which is which was not recorded during capture. See
 * docs/reverse-engineering.md for how to label them in about ten minutes.
 *
 * They are also specific to ONE physical unit. Use `setConstants` after capturing
 * your own.
 */
export const COMMANDS: ReadonlyArray<readonly [string, string]> = [
  ['0AAC', 'E540'],
  ['0AA8', '8220'],
  ['0AB2', 'EAC1'],
  ['0AB7', '9479'],
  ['0AB9', '0E69'],
  ['0AAF', 'CF28'],
  ['0A99', '2D5A'],
  ['0A8C', 'C673'],
  ['0AAD', 'FC98'],
  ['0ABD', '6909'],
];

/**
 * Is BLE advertising available? On iOS this also requires the Bluetooth permission
 * prompt to have been accepted.
 */
export function isSupported(): Promise<boolean> {
  return AxivuxBle.isSupported();
}

/**
 * Broadcast one command.
 *
 * @param index      0-based index into {@link COMMANDS}
 * @param durationMs how long to keep the advertisement up. 0 leaves it up until `stop()`.
 */
export function send(index: number, durationMs = 250): Promise<boolean> {
  return AxivuxBle.send(index, durationMs);
}

/** Broadcast an arbitrary (command, checksum) pair, e.g. one you captured yourself. */
export function sendRaw(command: string, checksum: string, durationMs = 250): Promise<boolean> {
  return AxivuxBle.sendRaw(command, checksum, durationMs);
}

/**
 * Hold a command by re-broadcasting on an interval, the way the vendor app does.
 * Call {@link stop} to release. Use this while a UI control is held down.
 */
export function hold(index: number, intervalMs = 200): Promise<boolean> {
  return AxivuxBle.hold(index, intervalMs);
}

/** Stop any repeating broadcast and take the advertisement down. */
export function stop(): Promise<boolean> {
  return AxivuxBle.stop();
}

/**
 * Replace the built-in device constants with ones captured from your own unit.
 *
 * @param head     five 16-bit UUID strings, e.g. ['08F9','B349','EEBE','5ACC','93C7']
 * @param tail     six 16-bit UUID strings of constant filler
 * @param commands array of [command, checksum] pairs
 */
export function setConstants(
  head: string[],
  tail: string[],
  commands: ReadonlyArray<readonly [string, string]>,
): Promise<boolean> {
  return AxivuxBle.setConstants(head, tail, commands.map((p) => [p[0], p[1]]));
}

/** Read back whatever constants the native side is currently using. */
export function getConstants(): Promise<{ head: string[]; tail: string[]; commands: string[][] }> {
  return AxivuxBle.getConstants();
}

export default {
  COMMANDS,
  isSupported,
  send,
  sendRaw,
  hold,
  stop,
  setConstants,
  getConstants,
};
