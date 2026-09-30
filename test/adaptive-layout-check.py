"""Exercise repeated width changes with an isolated preview store on an iPad simulator."""
import argparse
import os
import pathlib
import subprocess
import time

parser = argparse.ArgumentParser()
parser.add_argument('--device', required=True, help='Booted iPad simulator UUID')
parser.add_argument('--scenario', choices=('all', 'timeline', 'reflection', 'record-draft'), default='all')
args = parser.parse_args()
app = 'com.neoland.TimeRiver'


def simctl(*command, **kwargs):
    return subprocess.run(['xcrun', 'simctl', *command], **kwargs)


container = pathlib.Path(subprocess.check_output(
    ['xcrun', 'simctl', 'get_app_container', args.device, app, 'data'], text=True).strip())
lifetime = container / 'tmp/river-scene-lifetime.txt'
note_state = container / 'tmp/river-note-layout.txt'
draft_state = container / 'tmp/river-record-draft-layout.txt'
pages = ('timeline', 'reflection', 'record-draft') if args.scenario == 'all' else (args.scenario,)
for page in pages:
    simctl('terminate', args.device, app, check=False,
           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    lifetime.unlink(missing_ok=True)
    note_state.unlink(missing_ok=True)
    draft_state.unlink(missing_ok=True)
    flags = ['--preview-data', '--preview-diagnostics', '--qa-layout-resize',
             '-riverAppearance', 'light']
    if page == 'reflection':
        flags.append('--qa-reflection')
    elif page == 'record-draft':
        flags.append('--qa-record-draft-resize')
    launched = simctl('launch', args.device, app, *flags, check=True, capture_output=True, text=True)
    print(launched.stdout.strip(), flush=True)
    pid = int(launched.stdout.strip().rsplit(':', 1)[1])
    deadline = time.monotonic() + 35
    if page == 'timeline':
        # The resize sequence completes after 20s; allow cold launch to settle first.
        while not lifetime.exists() and time.monotonic() < deadline:
            time.sleep(0.2)
        assert lifetime.exists(), 'Scene never appeared'
        time.sleep(22)
        os.kill(pid, 0)  # A stale diagnostic file must not let a crashed app pass.
        assert lifetime.read_text().startswith('createdViews=1 '), lifetime.read_text()
        print('PASS timeline: original scene survives regular → compact → regular → compact → regular', flush=True)
    elif page == 'reflection':
        while not note_state.exists() and time.monotonic() < deadline:
            time.sleep(0.2)
        assert note_state.exists(), 'Note task did not survive the resize sequence'
        assert note_state.read_text() == 'noteStatePreserved=true', note_state.read_text()
        os.kill(pid, 0)
        print('PASS reflection: editor state and saved note survive repeated resizing', flush=True)
    else:
        while not draft_state.exists() and time.monotonic() < deadline:
            time.sleep(0.2)
        assert draft_state.exists(), 'Record-draft task did not complete'
        assert draft_state.read_text() == 'draftStatePreserved=true', draft_state.read_text()
        os.kill(pid, 0)
        assert lifetime.read_text().startswith('createdViews=1 '), lifetime.read_text()
        print('PASS record draft: category, subcategory and goal survive moving between compact sheet and regular popover', flush=True)
