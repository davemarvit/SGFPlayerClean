"""Offline-only stationary registration experiment against the verified 374 module."""
from pathlib import Path
import sys,json,os,subprocess
here=Path(__file__).resolve().parent
J=here.parents[3]
E=Path('/Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution')
sys.path.insert(0,str(E/'n11-delay374'))
from playback import inputs,protected,verify,Q,probe,admit_offline
assert J==Q.parent/'n11-375' and __debug__
base='e43712b79e2e031f04d33df81717ed23eb2a13ec'
runtime,_=verify(base)
admit_offline(Q,1_000_000_000)
orig=probe.read(probe.pin(E/'n11-374/evidence.json','61c85d768a7129eca4e11aa1ea165929b2257013105dff3520d2886442f119e4'))
def original(name):
 p=E/'n11-374/replay'/name
 return probe.pin(p,orig['pins'][str(p)]).read_text()
source=original('TestHarness.swift')
defs=source[:source.index('final class Log')]
loader=original('Fixtures.swift').split('@main')[0]
setup='''struct Context {
    let game: Save, grid: SetupCalibration.Grid, snapshot:ReferenceArchive.Snapshot
    let perimeter:WoodenBoardPerimeter.Snapshot
    let context:String
    var target:VerifiedDotMonitor.Target {
        .init(source:"ai",session:game.id,moveNumber:177,size:19,row:12,col:10,black:true,decisionReceivedAtUnix:1797761488.337195)
    }
    init() throws {
'''+source[source.index('        let home=URL'):source.index('    func delivered(')].replace('        reference=GrayFrame(image:snapshot.image)!','').replace('        gridNow=snapshot.calibration','').replace('        anchor=AutoGridDetector.trackingAnchor(frame:reference,calibration:snapshot.referenceCalibration)!','')+'}\n'
files=sorted(here.glob('*.swift'))
args=sys.argv[1:]
mode=args[0];tag=args[1]
assert tag.isalnum() and mode in ('build','run')
pins=inputs(); protect=protected()
d=J/tag
if mode=='build':
 d.mkdir()
 for sub in ('tmp','cache'):(d/sub).mkdir()
 (d/'Fixture.swift').write_text(defs+loader+setup)
 subprocess.run(['xcrun','swiftc','-O','-swift-version','5','-D','PHYSICAL_GO','-target','arm64-apple-macosx14.0','-parse-as-library','-module-cache-path',d/'cache','-I',runtime,'-L',runtime,'-lPhysicalGoTestRuntime','-Xlinker','-rpath','-Xlinker',runtime,d/'Fixture.swift',*files,'-o',d/'Measure'],check=True,env=dict(os.environ,TMPDIR=str(d/'tmp')))
 probe.output(d/'binding.json',dict(native=base,module=runtime.name,files={str(f):probe.digest(f) for f in [*files,d/'Fixture.swift',d/'Measure',here/'run.py']},inputs=pins,protected=protect))
else:
 data=probe.read(d/'binding.json')
 assert data['inputs']==pins and data['protected']==protect
 for f,h in data['files'].items():probe.pin(Path(f),h)
 name=args[2];assert name.isalnum()
 target=J/name;target.mkdir()
 paths=[p for p in pins if '/ActiveCaptures/' in p]+[p for p in pins if 'CoveredBorder' in p]
 assert len(paths)==24
 with (target/'data.jsonl').open('xb') as out:
  subprocess.run([d/'Measure',target,args[3],args[4],*paths],stdout=out,check=True,timeout=180,env=dict(TMPDIR=str(d/'tmp'),PATH=os.environ['PATH'],HOME=os.environ['HOME']))
 assert pins==inputs() and protect==protected()
 probe.output(target/'run.json',dict(build=tag,binding=probe.digest(d/'binding.json'),params=args[3:],data=probe.digest(target/'data.jsonl')))
