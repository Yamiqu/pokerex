import {getLocale, translate, type Locale} from './i18n.ts';
import type {Pane} from './types';

export function panesByTab(panes: Pane[]) {
  const tabs = new Map<string, Pane[]>();
  for (const pane of panes) {
    const group = tabs.get(pane.window);
    if (group) group.push(pane);
    else tabs.set(pane.window, [pane]);
  }
  return [...tabs];
}

export const isPaneRunning = (pane: Pane) =>
  !!pane.active || /^(busy|working|running|thinking|in_?progress)$/i.test(pane.signal || '');
export const awaitingApproval = (pane: Pane) => !!pane.requests.length || pane.signal === 'blocked';

export function relativeTime(at?: number, now = Date.now(), locale: Locale = getLocale()) {
  if (!at) return '';
  const seconds = Math.max(0, (now - at) / 1000);
  if (seconds < 60) return translate(locale, 'justNow');
  if (seconds < 3600) {
    const count = Math.floor(seconds / 60);
    return translate(locale, count === 1 ? 'oneMinuteAgo' : 'minutesAgo', {count});
  }
  const today = new Date(now);
  today.setHours(0, 0, 0, 0);
  const count = Math.floor(seconds / 3600);
  if (at >= today.getTime())
    return translate(locale, count === 1 ? 'oneHourAgo' : 'hoursAgo', {count});
  if (at >= today.setDate(today.getDate() - 1)) return translate(locale, 'yesterday');
  return new Date(at).toLocaleDateString(locale === 'zh' ? 'zh-CN' : 'en-US', {
    month: 'short',
    day: 'numeric',
  });
}

export function latestPane(panes: Pane[]) {
  return panes.reduce<Pane | undefined>(
    (latest, p) =>
      p.preview && (!latest || (p.updatedAt ?? 0) > (latest.updatedAt ?? 0)) ? p : latest,
    undefined,
  );
}
