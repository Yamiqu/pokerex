import type {Turn} from './types';

// The primary window owns both the order and the contents of shared turns.
// Place missing runs of rows beside their nearest shared turn. The cursor's
// boundary is needed when a whole page falls in a gap between live snapshots.
function insertMissing(primary: Turn[], other: Turn[], fallbackIndex: number): Turn[] {
  const positions = new Map(primary.map((turn, index) => [turn.id, index]));
  const seen = new Set<string>();
  const groups = new Map<number, Turn[]>();
  let missing: Turn[] = [];
  let afterAnchor = fallbackIndex;
  function insertAt(index: number) {
    if (!missing.length) return;
    groups.set(index, (groups.get(index) ?? []).concat(missing));
    missing = [];
  }
  for (const turn of other) {
    if (seen.has(turn.id)) continue;
    seen.add(turn.id);
    const index = positions.get(turn.id);
    if (index === undefined) {
      missing.push(turn);
    } else {
      insertAt(index);
      afterAnchor = index + 1;
    }
  }
  insertAt(afterAnchor);
  if (!groups.size) return primary;
  const result: Turn[] = [];
  for (let i = 0; i <= primary.length; i++) {
    for (const turn of groups.get(i) ?? []) result.push(turn);
    if (i < primary.length) result.push(primary[i]);
  }
  return result;
}

export function addOlderTurns(displayed: Turn[], page: Turn[], beforeId?: string) {
  const boundary = beforeId ? displayed.findIndex((turn) => turn.id === beforeId) : 0;
  return insertMissing(displayed, page, Math.max(0, boundary));
}

export function refreshTurns(displayed: Turn[], snapshot: Turn[]) {
  // A live turn is an ordered snapshot of its items, including pending deltas.
  // Keep older rows that have fallen outside the host's rolling 80-turn window.
  const live = new Set(snapshot.map((turn) => turn.id));
  const prefix = displayed.filter((turn) => !live.has(turn.id));
  return prefix.length ? prefix.concat(snapshot) : snapshot;
}
