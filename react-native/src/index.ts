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
 * **Ordered weakest to strongest**, ranked by hand against one physical unit: index 0 is the
 * lowest setting and index 9 the highest, so the index doubles as an intensity level. The
 * capture order was arbitrary and is not preserved; the trailing comments give the old index.
 *
 * These are specific to ONE physical unit. Use `setConstants` after capturing your own — and
 * re-rank them, since the ordering is a property of the unit too.
 */
export const COMMANDS: ReadonlyArray<readonly [string, string]> = [
  ['0ABD', '6909'], // was #9
  ['0AB9', '0E69'], // was #4
  ['0AB7', '9479'], // was #3
  ['0AB2', 'EAC1'], // was #2
  ['0AA8', '8220'], // was #1
  ['0AAC', 'E540'], // was #0
  ['0AAF', 'CF28'], // was #5
  ['0AAD', 'FC98'], // was #8
  ['0A99', '2D5A'], // was #6
  ['0A8C', 'C673'], // was #7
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
 * {@link COMMANDS} is sorted by intensity, so `index` is the intensity level: 0 is the
 * weakest setting, 9 the strongest. The toy runs only while it is hearing the command, so
 * this is a buzz lasting `durationMs` and no longer — use {@link hold} to keep it going.
 *
 * @param index      0-based index into {@link COMMANDS}. Higher is stronger.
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
 * Keep a command running by re-broadcasting on an interval, the way the vendor app does.
 * The toy stops when the advertisements stop, so this is how anything runs for longer than
 * one `send`. Call {@link stop} to turn the toy off.
 */
export function hold(index: number, intervalMs = 200): Promise<boolean> {
  return AxivuxBle.hold(index, intervalMs);
}

/** Stop broadcasting, which stops the toy — silence is the off switch. */
export function stop(): Promise<boolean> {
  return AxivuxBle.stop();
}

/**
 * Replace the built-in device constants with ones captured from your own unit.
 *
 * @param head     five 16-bit UUID strings, e.g. ['08F9','B349','EEBE','5ACC','93C7']
 * @param tail     six 16-bit UUID strings of constant filler
 * @param commands array of [command, checksum] pairs, weakest first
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
