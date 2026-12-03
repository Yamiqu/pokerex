"""Developer UI check, invoked by check-simulator.py --case reading on its explicit simulator/lab."""
import json
import sqlite3
import time


def check(t, *, ax, rex, lab, tap, nodes, lookup, find, until, enabled, trace, mark):
    def pane(*args):
        return rex(args[0], '-s', t['session'], '-b', t['block'], *args[1:])

    def open_target(session):
        for _ in range(8):
            ns = nodes()
            if lookup(ns, id='list.create'):
                break
            tap('nav.back')
        if not lookup(nodes(), id='session.' + session):
            ax('tap', '--label', '刷新')
        find(id='session.' + session)
        tap('session.' + session)

    def swipe(x1, y1, x2, y2):
        ax('swipe', '--start-x', x1, '--start-y', y1,
           '--end-x', x2, '--end-y', y2, '--duration', '.5')

    def stable(read):
        prev = None
        stable_since = time.monotonic()
        def sample():
            nonlocal prev, stable_since
            result = read()
            if result != prev:
                prev, stable_since = result, time.monotonic()
            return result if time.monotonic() - stable_since > .6 else None
        return until(sample, 15)

    def rows():
        ns = nodes()
        view = lookup(ns, id='chat.timeline')['frame']
        return {n['AXLabel']: round(n['frame']['y'] - view['y'], 2)
                for n in ns if (n.get('AXLabel') or '').startswith('PF-Reading-')
                and 0 <= n['frame']['y'] - view['y'] < view['height'] - 25}

    def grid():
        g = find(label='终端画面')['frame']
        return tuple(round(g[k], 2) for k in ('x', 'y', 'width', 'height'))

    def seed(number):
        label = f'PF-Reading-{number:02}'
        pane('send', label)
        pane('send-key', 'enter')
        def arrived():
            with sqlite3.connect((lab/'state/state.sqlite').as_uri()+'?mode=ro', uri=True) as conn:
                row = conn.execute('select history from bindings where session=? and block=?',
                                   (t['session'], t['block'])).fetchone()
            return row and row[0] and any(
                i['type'] == 'agentMessage' and label in i['text']
                for turn in json.loads(row[0]) for i in turn['items'])
        until(arrived)

    for i in range(1, 31):
        seed(i)
    find(label='PF-Reading-30')
    # The form may have left a keyboard transition in flight; return to settled chat.
    tap('tab.终端')
    tap('tab.会话')
    stable(rows)
    for _ in range(8):
        swipe(180, 270, 180, 615)
        before = stable(rows)
        if before and min(before) > 'PF-Reading-03' and max(before) < 'PF-Reading-27':
            break
    assert before and max(before) < 'PF-Reading-27', before
    size = json.dumps({'columns': 150, 'rows': 75})
    rex('block', 'call', '-s', t['session'], '-b', t['block'], 'resize', size)
    tap('tab.终端')
    until(lambda: enabled('key.right') and grid()[2] > 800)
    origin = stable(grid)
    swipe(318, 628, 131, 344)
    a_grid = stable(grid)
    assert all(origin[i] - a_grid[i] > 20 for i in (0, 1)), (origin, a_grid)

    other = json.loads(rex('new', 'PF reading control', '-c', lab/'work', '--shell', 'none', '--json', '--', '/bin/cat'))
    b = other['session_id']
    rex('block', 'call', '-s', b, '-b', other['initial_windows'][0]['block_ids'][0], 'resize', size)
    open_target(b)
    until(lambda: enabled('key.right') and grid()[2] > 800)
    b_grid = stable(grid)
    assert all(abs(b_grid[i] - origin[i]) < 2 for i in (0, 1)), (origin, b_grid)
    gate = lab/'hold-screen'
    start = len(trace())
    gate.touch()
    try:
        open_target(t['session'])
        find(id='key.right')
        def held_frame():
            recent = trace()[start:]
            return any(row.get('kind') == 'screen' and row.get('block') == t['block']
                       and i + 1 < len(recent) and 'held' in recent[i + 1]
                       for i, row in enumerate(recent))
        until(held_frame)
        assert not enabled('key.right')
        button = find(id='key.right')['frame']
        ax('tap', '-x', button['x'] + button['width'] / 2, '-y', button['y'] + button['height'] / 2)
        assert not any(row.get('kind') == 'key' and row.get('block') == t['block'] for row in trace()[start:])
    finally:
        gate.unlink(missing_ok=True)
    until(lambda: enabled('key.right') and grid()[2] > 800)
    returned = stable(grid)
    assert all(abs(a_grid[i] - returned[i]) < 2 for i in (0, 1)), (a_grid, returned)
    tap('tab.会话')
    after = stable(rows)
    assert before.keys() == after.keys() and all(abs(before[k] - after[k]) < 2 for k in before), (before, after)
    # Open A again directly; persisted reading and follow-latest are independent.
    open_target(t['session'])
    again = stable(rows)
    assert after.keys() == again.keys() and all(abs(after[k] - again[k]) < 2 for k in after)
    seed(31)
    find(id='chat.latest')
    tap('chat.latest')
    until(lambda: 'PF-Reading-31' in rows())
    open_target(b)
    seed(32)
    open_target(t['session'])
    until(lambda: 'PF-Reading-32' in rows())
    mark('targetRevisit', dict(rowsBefore=before, rowsAfter=after, sameTarget=again, gridA=a_grid,
                               gridB=b_grid, gridAReopened=returned, gridOrigin=origin,
                               disabledBeforeFreshFrame=True, followedLatestOnReturn=True))
