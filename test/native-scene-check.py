# Run after installing a Debug build on the booted iPhone simulator.
# Uses the isolated --preview-data database; never opens the production store.
import subprocess,time,pathlib,argparse
parser=argparse.ArgumentParser()
parser.add_argument("--device", default="booted")
device=parser.parse_args().device
pathlib.Path('/tmp/river-realitykit-review').mkdir(exist_ok=True)
container=pathlib.Path(subprocess.check_output(['xcrun','simctl','get_app_container',device,'com.neoland.TimeRiver','data'],text=True).strip())
diag=container/'tmp/river-scene.txt'; lifetime=container/'tmp/river-scene-lifetime.txt'
for flag in ['--qa-record-menu','--qa-native-tabs','--river-reduced-motion']:
 subprocess.run(['xcrun','simctl','terminate',device,'com.neoland.TimeRiver'],check=False,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
 diag.unlink(missing_ok=True);lifetime.unlink(missing_ok=True)
 args=['xcrun','simctl','launch',device,'com.neoland.TimeRiver','--preview-data','--preview-diagnostics',flag]
 if flag=='--river-reduced-motion':args+=['--river-stage','0']
 subprocess.run(args,check=True)
 deadline=time.monotonic()+40;states=[];previous=None;ready=None
 while time.monotonic()<deadline:
  if diag.exists():
   value=diag.read_text()
   if value and value!=previous:
    if ready is None:ready=time.monotonic()
    states.append(value);previous=value
   if ready and time.monotonic()-ready>10:break
  time.sleep(.15)
 print(flag, '\n'+'\n'.join(states),flush=True)
 assert states, 'No diagnostics'
 assert 'createdViews=1' in lifetime.read_text(),lifetime.read_text()
 if flag=='--river-reduced-motion':
  assert all('animationSubscribed=false' in s and 'clock=0.0 ' in s for s in states)
  subprocess.run(['xcrun','simctl','io',device,'screenshot','/tmp/river-realitykit-review/stage-0.png'],check=True)
 else:
  started = next(i for i,s in enumerate(states) if 'active=true' in s)
  paused = next(i for i,s in enumerate(states) if i > started and 'active=false' in s and 'animationSubscribed=false' in s)
  assert any('active=true' in s and 'animationSubscribed=true' in s for s in states[paused+1:]), 'No resume after pause'
  assert 'active=true' in states[-1] and 'animationSubscribed=true' in states[-1], 'Did not resume'
 print('PASS '+flag+' '+lifetime.read_text(),flush=True)
