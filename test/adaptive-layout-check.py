"""Exercise repeated width changes with an isolated preview store on an iPad simulator."""
import argparse
import pathlib
import subprocess
import time

parser = argparse.ArgumentParser()
parser.add_argument('--device', required=True, help='Booted iPad simulator UUID')
args = parser.parse_args()
app = 'com.neoland.TimeRiver'


def simctl(*command, **kwargs):
    return subprocess.run(['xcrun', 'simctl', *command], **kwargs)


container = pathlib.Path(subprocess.check_output(
    ['xcrun', 'simctl', 'get_app_container', args.device, app, 'data'], text=True).strip())
lifetime = container / 'tmp/river-scene-lifetime.txt'
note_state = container / 'tmp/river-note-layout.txt'
for page in ('timeline', 'reflection'):
    simctl('terminate', args.device, app, check=False,
           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    lifetime.unlink(missing_ok=True)
    note_state.unlink(missing_ok=True)
    flags = ['--preview-data', '--preview-diagnostics', '--qa-layout-resize',
             '-riverAppearance', 'light']
    if page == 'reflection':
        flags.append('--qa-reflection')
    simctl('launch', args.device, app, *flags, check=True)
    deadline = time.monotonic() + 35
    if page == 'timeline':
        # The resize sequence completes after 20s; allow cold launch to settle first.
        while not lifetime.exists() and time.monotonic() < deadline:
            time.sleep(0.2)
        assert lifetime.exists(), 'Scene never appeared'
        time.sleep(22)
        assert lifetime.read_text().startswith('createdViews=1 '), lifetime.read_text()
        print('PASS timeline: original scene survives full → 390 → 740 → 660 → full widths', flush=True)
    else:
        while not note_state.exists() and time.monotonic() < deadline:
            time.sleep(0.2)
        assert note_state.exists(), 'Note task did not survive the resize sequence'
        assert note_state.read_text() == 'noteStatePreserved=true', note_state.read_text()
        print('PASS reflection: editor state and saved note survive repeated resizing', flush=True)
