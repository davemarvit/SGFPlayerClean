"""Guard the existing capture reserve and queue only finished builds."""
import sys, tempfile, unittest, json
from pathlib import Path
from unittest.mock import patch
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from scripts import storage_policy as policy
class StorageTests(unittest.TestCase):
    def test_admission(self):
        with patch.object(policy.shutil,'disk_usage') as space:
            space.return_value.free=48*policy.GB
            self.assertEqual(policy.admit('.',4*policy.GB,2*policy.GB),42*policy.GB)
            with self.assertRaises(SystemExit):policy.admit('.',4*policy.GB,2*policy.GB+1)
            with self.assertRaises(ValueError):policy.admit('.',0,-1)
    def test_build_record(self):
        with tempfile.TemporaryDirectory() as temp:
            root=Path(temp).resolve()
            with patch.object(policy,'STATE',root/'index'):
                file=root/'sample.app/Contents/MacOS/PhysicalGo'
                file.parent.mkdir(parents=True)
                file.write_bytes(b'test')
                key=policy.signed_build(root/'sample.app',dict(CFBundleVersion='340'))
                data=json.loads((root/'index/builds'/(key+'.json')).read_text())
                self.assertEqual(data['packaging'],'review-pax')
                self.assertEqual(data['bytes'],4)
if __name__=='__main__':unittest.main()
