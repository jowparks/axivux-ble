/**
 * AXIVUX React Native demo.
 *
 * Exercises the module in ../../react-native through its public JS API — the same code
 * path an app installing `axivux-ble` from npm would take. On iOS the native side is
 * react-native/ios/AxivuxBle.swift; on Android it is the Kotlin module.
 *
 * COMMANDS is sorted weakest to strongest, so a command index is an intensity level and
 * the slider is just `send(level)`.
 *
 * Advertising needs real hardware. In the Simulator `isSupported()` stays false and every
 * send is a no-op.
 */

import React, {useCallback, useEffect, useRef, useState} from 'react';
import {
  LayoutChangeEvent,
  PanResponder,
  SafeAreaView,
  ScrollView,
  StatusBar,
  StyleSheet,
  Text,
  TouchableOpacity,
  View,
  useColorScheme,
} from 'react-native';
import {COMMANDS, getConstants, hold, isSupported, send, stop} from 'axivux-ble';

/** How long a one-shot advertisement stays up. */
const PULSE_MS = 250;
/** How often a repeating broadcast re-sends. The vendor app does ~15/s. */
const REPEAT_MS = 200;

export default function App() {
  const isDark = useColorScheme() === 'dark';
  const theme = isDark ? dark : light;

  const [ready, setReady] = useState(false);
  const [level, setLevel] = useState(0);
  const [broadcasting, setBroadcasting] = useState(false);
  const [latched, setLatched] = useState(false);
  const [log, setLog] = useState<string[]>([]);

  const note = useCallback((line: string) => {
    const stamp = new Date().toLocaleTimeString();
    setLog(prev => [`${stamp}  ${line}`, ...prev].slice(0, 40));
  }, []);

  // isSupported() reflects the CBPeripheralManager state, which is not known at launch —
  // it settles a beat after the Bluetooth stack comes up, and again when the user answers
  // the permission prompt. Poll until it goes true.
  useEffect(() => {
    let cancelled = false;
    const tick = async () => {
      try {
        const ok = await isSupported();
        if (!cancelled) {
          setReady(ok);
        }
        if (ok && !cancelled) {
          const c = await getConstants();
          note(`ready — ${c.commands.length} commands, head ${c.head.join(' ')}`);
          return;
        }
      } catch (e) {
        if (!cancelled) {
          note(`isSupported failed: ${String(e)}`);
        }
        return;
      }
      if (!cancelled) {
        setTimeout(tick, 500);
      }
    };
    tick();
    return () => {
      cancelled = true;
    };
  }, [note]);

  const startRepeating = async (next: number) => {
    if (!ready) {
      note(`repeat level ${next} FAILED — Bluetooth not ready`);
      return;
    }
    setBroadcasting(true);
    await hold(next, REPEAT_MS);
    note(`repeat level ${next} (${COMMANDS[next][0]}) every ${REPEAT_MS}ms`);
  };

  const stopRepeating = async () => {
    setBroadcasting(false);
    await stop();
    note('stop broadcasting');
  };

  const onLevel = async (next: number) => {
    setLevel(next);
    if (!ready) {
      return;
    }
    // Moving the slider mid-broadcast retargets it; otherwise it is a one-shot, which is
    // enough because the toy latches whatever it last heard.
    if (broadcasting) {
      await hold(next, REPEAT_MS);
      note(`repeat level ${next} (${COMMANDS[next][0]})`);
    } else {
      const ok = await send(next, PULSE_MS);
      note(`${ok ? 'send' : 'send FAILED'} level ${next} (${COMMANDS[next][0]})`);
    }
  };

  const onToggleLatch = async () => {
    if (latched) {
      setLatched(false);
      await stopRepeating();
    } else {
      setLatched(true);
      await startRepeating(level);
    }
  };

  const accent = isDark ? '#5b8dd9' : '#2f6fd0';
  const track = isDark ? '#3a3a3c' : '#d8d8dc';

  return (
    <SafeAreaView style={[styles.root, theme.root]}>
      <StatusBar barStyle={isDark ? 'light-content' : 'dark-content'} />
      <ScrollView contentContainerStyle={styles.content}>
        <Text style={[styles.title, theme.text]}>AXIVUX RN Demo</Text>

        <View style={[styles.card, styles.statusRow, theme.card]}>
          <View
            style={[
              styles.dot,
              {backgroundColor: broadcasting ? accent : ready ? '#34c759' : '#ff9500'},
            ]}
          />
          <Text style={[styles.status, theme.text]}>
            {broadcasting
              ? `Broadcasting level ${level}`
              : ready
              ? 'Ready'
              : 'Waiting for Bluetooth (Simulator cannot advertise)'}
          </Text>
        </View>

        <View style={[styles.card, styles.section, theme.card]}>
          <View style={styles.rowBetween}>
            <Text style={[styles.sectionTitle, theme.text]}>Intensity</Text>
            <Text style={[styles.sectionValue, theme.dim]}>
              level {level} · {COMMANDS[level][0]}
            </Text>
          </View>
          <LevelSlider
            levels={COMMANDS.length}
            value={level}
            disabled={!ready}
            accent={accent}
            track={track}
            onChange={onLevel}
          />
          <Text style={[styles.hint, theme.dim]}>
            Ten discrete modes ranked by hand, not a continuous ramp. Level 0 is the weakest
            command and is probably the off command — that has not been confirmed.
          </Text>
        </View>

        <TouchableOpacity
          activeOpacity={1}
          disabled={!ready || latched}
          style={[
            styles.bigButton,
            styles.section,
            theme.card,
            broadcasting && !latched && {backgroundColor: accent},
            (!ready || latched) && styles.disabled,
          ]}
          onPressIn={() => startRepeating(level)}
          onPressOut={stopRepeating}>
          <Text
            style={[
              styles.bigButtonText,
              {color: broadcasting && !latched ? '#fff' : accent},
            ]}>
            {latched ? 'Latched on' : 'Hold to send'}
          </Text>
        </TouchableOpacity>

        <TouchableOpacity
          disabled={!ready}
          style={[
            styles.bigButton,
            styles.gap,
            {backgroundColor: latched ? '#ff3b30' : accent},
            !ready && styles.disabled,
          ]}
          onPress={onToggleLatch}>
          <Text style={[styles.bigButtonText, styles.onAccent]}>
            {latched ? 'Stop' : 'Keep sending'}
          </Text>
        </TouchableOpacity>

        <Text style={[styles.hint, theme.dim]}>
          Holding re-sends while your finger is down. Keep sending latches it on. Neither stops
          the toy: dropping the advertisement leaves it running the last command it heard —
          slide to level 0 for that.
        </Text>

        <View style={styles.rowBetween}>
          <Text style={[styles.sectionTitle, styles.section, theme.text]}>Log</Text>
          <TouchableOpacity onPress={() => setLog([])} disabled={log.length === 0}>
            <Text style={[styles.clear, theme.dim]}>Clear</Text>
          </TouchableOpacity>
        </View>
        {log.length === 0 ? (
          <Text style={[styles.logLine, theme.dim]}>Nothing broadcast yet.</Text>
        ) : (
          log.map((line, i) => (
            <Text key={i} style={[styles.logLine, theme.dim]}>
              {line}
            </Text>
          ))
        )}
      </ScrollView>
    </SafeAreaView>
  );
}

/**
 * A ten-notch slider. RN core dropped Slider in 0.60 and @react-native-community/slider
 * would mean another pod install, so this is the short version: one PanResponder, snap to
 * the nearest notch, fire onChange only when the notch actually changes.
 */
function LevelSlider({
  levels,
  value,
  disabled,
  accent,
  track,
  onChange,
}: {
  levels: number;
  value: number;
  disabled: boolean;
  accent: string;
  track: string;
  onChange: (level: number) => void;
}) {
  const width = useRef(0);
  // The PanResponder is created once, so it would close over the first render's props.
  // Keep the live ones in a ref.
  const latest = useRef({levels, value, disabled, onChange});
  latest.current = {levels, value, disabled, onChange};

  const emit = (x: number) => {
    const {levels: n, value: current, disabled: off, onChange: fire} = latest.current;
    if (off || width.current <= 0) {
      return;
    }
    const ratio = Math.max(0, Math.min(1, x / width.current));
    const next = Math.round(ratio * (n - 1));
    if (next !== current) {
      fire(next);
    }
  };

  const responder = useRef(
    PanResponder.create({
      onStartShouldSetPanResponder: () => true,
      onMoveShouldSetPanResponder: () => true,
      onPanResponderGrant: e => emit(e.nativeEvent.locationX),
      onPanResponderMove: e => emit(e.nativeEvent.locationX),
    }),
  ).current;

  const onLayout = (e: LayoutChangeEvent) => {
    width.current = e.nativeEvent.layout.width;
  };

  const filled = levels > 1 ? value / (levels - 1) : 0;

  return (
    <View
      style={[sliderStyles.hitbox, disabled && styles.disabled]}
      onLayout={onLayout}
      {...responder.panHandlers}>
      <View style={[sliderStyles.track, {backgroundColor: track}]}>
        <View style={[sliderStyles.fill, {backgroundColor: accent, width: `${filled * 100}%`}]} />
      </View>
      <View style={sliderStyles.notches} pointerEvents="none">
        {Array.from({length: levels}, (_, i) => (
          <View
            key={i}
            style={[
              sliderStyles.notch,
              {backgroundColor: i <= value ? accent : track},
              i === value && sliderStyles.thumb,
            ]}
          />
        ))}
      </View>
    </View>
  );
}

const sliderStyles = StyleSheet.create({
  hitbox: {height: 44, justifyContent: 'center'},
  track: {height: 4, borderRadius: 2, overflow: 'hidden'},
  fill: {height: 4},
  notches: {
    ...StyleSheet.absoluteFillObject,
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
  },
  notch: {width: 6, height: 6, borderRadius: 3},
  thumb: {width: 20, height: 20, borderRadius: 10},
});

const styles = StyleSheet.create({
  root: {flex: 1},
  content: {padding: 16, paddingBottom: 48},
  title: {fontSize: 22, fontWeight: '700', marginBottom: 16, textAlign: 'center'},
  card: {borderRadius: 10, padding: 12},
  section: {marginTop: 20},
  gap: {marginTop: 10},
  sectionTitle: {fontSize: 17, fontWeight: '700'},
  sectionValue: {fontSize: 13, fontFamily: 'Menlo'},
  rowBetween: {flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between'},
  statusRow: {flexDirection: 'row', alignItems: 'center'},
  dot: {width: 10, height: 10, borderRadius: 5, marginRight: 10},
  status: {fontSize: 14, flexShrink: 1},
  hint: {fontSize: 12, marginTop: 10},
  bigButton: {borderRadius: 12, paddingVertical: 18, alignItems: 'center'},
  bigButtonText: {fontSize: 17, fontWeight: '700'},
  onAccent: {color: '#fff'},
  disabled: {opacity: 0.4},
  clear: {fontSize: 12, marginTop: 20},
  logLine: {fontSize: 12, fontFamily: 'Menlo', marginTop: 4},
});

const light = StyleSheet.create({
  root: {backgroundColor: '#f2f2f7'},
  card: {backgroundColor: '#fff'},
  text: {color: '#000'},
  dim: {color: '#6c6c70'},
});

const dark = StyleSheet.create({
  root: {backgroundColor: '#000'},
  card: {backgroundColor: '#1c1c1e'},
  text: {color: '#fff'},
  dim: {color: '#98989f'},
});
