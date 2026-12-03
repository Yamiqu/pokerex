import {useCallback, useEffect, useRef, useState} from 'react';
import {phone} from './store';
import type {Connection, Target, TerminalSize, ViewportRequest} from './types';

type Geometry = TerminalSize & {owner: string};

export function useTerminalViewport(
  mac: string,
  target: Target,
  c: Connection | undefined,
  enabled: boolean,
  event?: string,
) {
  const [geometry, setGeometry] = useState<Geometry>();
  const request = useRef<ViewportRequest | undefined>(undefined);
  const followingScreen = enabled && !!c?.terminalViewport;
  // A resize keeps the same Rex client. Release only when leaving this view,
  // not between keyboard animation frames or during a rotation.
  useEffect(() => {
    if (!followingScreen || !c) return;
    return () => {
      const last = request.current;
      request.current = undefined;
      if (last && last.seq === c.viewportSeq && c.ready) {
        c.viewportSeq = last.seq + 1;
        phone
          .rpc(mac, 'terminalViewport', {...target, seq: c.viewportSeq, size: null}, c)
          .catch(() => {});
      }
    };
  }, [mac, target, c, followingScreen]);

  const sendSize = useCallback(
    (take: boolean) => {
      if (!followingScreen || !c || !geometry || !phone.matches(mac, target, c)) return;
      const {columns, rows} = geometry;
      const seq = (c.viewportSeq ?? 0) + 1;
      c.viewportSeq = seq;
      const size = {columns, rows, take};
      request.current = {seq, ...size};
      phone.rpc(mac, 'terminalViewport', {...target, event, seq, size}, c).catch(() => {});
    },
    [followingScreen, c, geometry, mac, target, event],
  );

  useEffect(() => {
    if (!followingScreen || !geometry) return;
    const last = request.current;
    if (!last) {
      sendSize(true);
      return;
    }
    if (last.columns === geometry.columns && last.rows === geometry.rows) return;
    const timer = setTimeout(() => sendSize(false), 100);
    return () => clearTimeout(timer);
  }, [followingScreen, geometry, sendSize]);

  const lastClaim = useRef(0);
  function focusViewport(frame: TerminalSize) {
    const current = request.current;
    if (
      !current ||
      current.seq !== c?.viewportSeq ||
      (current.columns === frame.columns && current.rows === frame.rows)
    )
      return;
    // Mac may have taken over while the phone was still showing this pane.
    // Only a fresh interaction takes it back. Passive frames never compete.
    if (Date.now() - lastClaim.current < 1000) return;
    lastClaim.current = Date.now();
    sendSize(true);
  }
  return {followingScreen, setGeometry, request, focusViewport};
}
