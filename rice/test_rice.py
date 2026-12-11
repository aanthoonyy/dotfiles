"""Run with: python3 ~/.config/rice/test_rice.py"""
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).parent))
from status import WIDTHS, targets_for  # noqa: E402


def check_targets(unit):
    # i3bar measures each min_width string separately, in whole pixels.
    widths = {name: round(count * unit) for name, count in WIDTHS.items()}
    starts = {}
    x = 1600
    for name, width in widths.items():
        starts[name] = x
        x += width
    for name in WIDTHS:
        event = {'name': name, 'x': starts[name] + 5, 'relative_x': 5,
                 'y': 1055, 'relative_y': 5, 'height': 26,
                 'width': widths[name]}
        targets = targets_for(event, name)
        json.dumps(targets)
        assert list(targets) == list(WIDTHS)
        for key in WIDTHS:
            rect = targets[key]
            center = starts[key] + widths[key] / 2
            assert rect[0] <= center <= rect[0] + rect[2], (unit, name, key, rect)
            assert rect[1] == 1050 and rect[3] == 26, (key, rect)


def check_click():
    import io
    from unittest.mock import patch
    import status
    event = {'name': 'power', 'button': 1, 'x': 1900, 'relative_x': 3,
             'y': 1055, 'relative_y': 5, 'width': 28, 'height': 26}
    with patch.object(sys, 'stdin', io.StringIO(json.dumps(event) + '\n')):
        with patch.object(status.subprocess, 'Popen') as popen:
            status.handle_clicks()
    payload = json.loads(popen.call_args[0][0][2])
    assert payload['panel'] == 'power'
    assert list(payload['targets']) == list(WIDTHS)
    assert payload['targets']['sound'][1] == 1050


for scale in (7, 7.1, 14.4):
    check_targets(scale)
assert targets_for({'name': 'power', 'x': 0, 'relative_x': 0}, 'power') == {}
check_click()
print('ok')
