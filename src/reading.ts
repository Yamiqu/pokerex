export type RowBox = {y: number; height: number};
export type ChatPosition = {
  follow: boolean;
  y: number;
  turn?: string;
  within?: number;
  unread?: boolean;
};
export const atLatest: ChatPosition = {follow: true, y: 0};

export function locateRow(y: number, boxes: ReadonlyMap<string, RowBox>): ChatPosition {
  let first: [string, RowBox] | undefined;
  for (const entry of boxes) {
    const box = entry[1];
    if (box.height > 0 && box.y + box.height > y && (!first || box.y < first[1].y)) first = entry;
  }
  return first ? {follow: false, y, turn: first[0], within: y - first[1].y} : {follow: false, y};
}

export function restoreY(position: ChatPosition, boxes: ReadonlyMap<string, RowBox>) {
  const row = position.turn && boxes.get(position.turn);
  return row ? row.y + (position.within ?? 0) : position.y;
}
