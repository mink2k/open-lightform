#!/usr/bin/env python3
"""Offline-Test für publisher.py. Braucht ffmpeg und ffprobe, keinen LF1."""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
import zipfile

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent.parent / 'Resources/LF1Tools'))
import publisher


@unittest.skipUnless(shutil.which('ffmpeg') and shutil.which('ffprobe'), 'ffmpeg fehlt')
class SequenceTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.folder = Path(temp.name)
        self.dest = self.folder / 'show.zip'
        for index, color in enumerate(('red', 'blue')):
            subprocess.run(['ffmpeg', '-nostdin', '-v', 'error', '-f', 'lavfi', '-i',
                            f'color={color}:s=320x180:r=30:d=1',
                            str(self.folder / f'scene-{index}.mp4')], check=True)
        (self.folder / 'names.json').write_text(json.dumps(['Rot', 'Blau']))

    def manifest(self):
        with zipfile.ZipFile(self.dest) as z:
            data = json.loads(z.read('manifest.json'))
            for slide in data['slides']:
                self.assertIn(slide['content'], z.namelist())
                self.assertIn(slide['audioReactiveMask'], z.namelist())
        return data

    def seconds(self, slide):
        return float(slide['duration'].rstrip('s'))

    def test_scenes(self):
        publisher.sequence(self.folder, self.dest, 'Test', 'scenes', [2, 1])
        slides = self.manifest()['slides']
        self.assertEqual([s['name'] for s in slides], ['Rot', 'Blau'])
        self.assertAlmostEqual(self.seconds(slides[0]), 2, delta=0.1)
        self.assertAlmostEqual(self.seconds(slides[1]), 1, delta=0.1)
        self.assertEqual([s['looping'] for s in slides], ['true', 'true'])

    def test_loop(self):
        publisher.sequence(self.folder, self.dest, 'Test', 'loop', [2, 1])
        slides = self.manifest()['slides']
        self.assertEqual(len(slides), 1)
        self.assertEqual(slides[0]['name'], 'AllScenesLoop')
        self.assertEqual(self.manifest()['name'], 'AllScenesLoop')
        self.assertEqual(slides[0]['looping'], 'true')
        self.assertAlmostEqual(self.seconds(slides[0]), 3, delta=0.1)

    def test_missing_clip_leaves_no_archive(self):
        (self.folder / 'scene-1.mp4').unlink()
        for mode in ('scenes', 'loop'):
            with self.assertRaises(subprocess.CalledProcessError):
                publisher.sequence(self.folder, self.dest, 'Test', mode, [1, 1])
            self.assertFalse(self.dest.exists())


if __name__ == '__main__':
    unittest.main()
