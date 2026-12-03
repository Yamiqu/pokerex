import {t, useI18n} from './i18n';
import React from 'react';
import {Pressable, StyleSheet, Text} from 'react-native';
import {haptic, useTheme} from './theme';
import {SymbolIcon} from './ui';

const segments = [
  {chat: true, label: 'chat', icon: 'bubble.left.and.bubble.right'},
  {chat: false, label: 'terminal', icon: 'terminal'},
] as const;

export function DetailSwitch({
  chat,
  toggle,
  darkSurface = false,
}: {
  chat: boolean;
  toggle: () => void;
  darkSurface?: boolean;
}) {
  useI18n();
  const {palette} = useTheme();
  const terminal = darkSurface || !chat;
  const dark = terminal || palette.dark;
  function change() {
    haptic('selection');
    toggle();
  }
  return (
    <Pressable
      testID={chat ? 'tab.终端' : 'tab.会话'}
      accessible
      accessibilityRole="button"
      accessibilityLabel={chat ? t('switchToTerminal') : t('switchToChat')}
      accessibilityValue={{text: t(chat ? 'chat' : 'terminal')}}
      hitSlop={{top: 4, bottom: 4}}
      onPress={change}
      style={[styles.track, {backgroundColor: terminal ? '#1E2020' : palette.fill}]}
    >
      {segments.map(({chat: isChat, label, icon}) => {
        const selected = chat === isChat;
        const color = selected
          ? dark
            ? '#FFFFFF'
            : palette.ink
          : terminal
          ? '#B5B7B7'
          : palette.secondary;
        return (
          <Pressable
            key={t(label)}
            accessible={false}
            accessibilityElementsHidden
            importantForAccessibility="no-hide-descendants"
            onPress={() => {
              if (!selected) change();
            }}
            style={({pressed}) => [
              styles.segment,
              selected && [styles.highlight, {backgroundColor: dark ? '#323434' : '#FFFFFF'}],
              pressed && !selected && {opacity: 0.65},
            ]}
          >
            <SymbolIcon name={icon} size={14} weight="semibold" color={color} />
            <Text numberOfLines={1} style={[styles.label, {color}]}>
              {t(label)}
            </Text>
          </Pressable>
        );
      })}
    </Pressable>
  );
}

const styles = StyleSheet.create({
  track: {
    alignSelf: 'center',
    flexDirection: 'row',
    height: 36,
    borderRadius: 18,
    padding: 3,
    gap: 4,
  },
  segment: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'center',
    gap: 5,
    borderRadius: 15,
    paddingHorizontal: 10,
  },
  highlight: {
    shadowColor: '#000000',
    shadowOpacity: 0.13,
    shadowOffset: {height: 1, width: 0},
    shadowRadius: 2,
  },
  label: {fontSize: 13, fontWeight: '600'},
});
