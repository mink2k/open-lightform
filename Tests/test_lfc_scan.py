"""Offline tests for the scan helper; no hardware, network, or gRPC needed."""
from contextlib import redirect_stdout
import io
from pathlib import Path
import runpy
import tempfile
import unittest
from unittest.mock import Mock, patch
from urllib.request import Request

HELPER = Path(__file__).resolve().parents[1] / "Resources" / "LF1Tools" / "scan.py"
SCAN = runpy.run_path(str(HELPER))
MAIN = SCAN["main"]
DOC_FILES = {
    "camera.jpg", "projector.jpg", "projector1.jpg", "mask.png",
    "disparity.png", "invDisparity.png", "invMaskDistance.png",
}


def fixture(name):
    # Synthetic signatures only: the Swift importer validates full image decoding.
    return (b"\x89PNG\r\n\x1a\n" if name.endswith(".png") else b"\xff\xd8") + b"fixture"


class TestScanHelper(unittest.TestCase):
    def test_lfc_fetches_seven_files_using_get_without_trigger_or_redirect(self):
        opener = Mock()
        def get(request, *, timeout):
            self.assertIsInstance(request, Request)
            self.assertEqual(request.get_method(), "GET")
            self.assertTrue(request.full_url.startswith("http://192.0.2.5:7345/scan/0/"))
            self.assertEqual(timeout, 20)
            return io.BytesIO(fixture(request.full_url.rsplit("/", 1)[-1]))
        opener.open.side_effect = get
        no_scan = Mock(side_effect=AssertionError("LFC must not launch a scan"))
        with tempfile.TemporaryDirectory() as dest, redirect_stdout(io.StringIO()), \
                patch.dict(MAIN.__globals__, scan=no_scan), \
                patch("urllib.request.build_opener", return_value=opener) as build:
            MAIN(["lfc-abrufen", "192.0.2.5", dest])
            folders = list(Path(dest).iterdir())
            self.assertEqual(len(folders), 1)
            self.assertTrue(folders[0].name.startswith("LFC-Scan-"))
            self.assertEqual({file.name for file in folders[0].iterdir()}, DOC_FILES)
            self.assertEqual(opener.open.call_count, 7)
            for name in DOC_FILES:
                self.assertEqual((folders[0] / name).read_bytes(), fixture(name))
            redirection_handler = build.call_args.args[1]
            self.assertIsInstance(redirection_handler, SCAN["NoRedirect"])
            self.assertIsNone(redirection_handler.redirect_request(None, None, 302, "", {}, "http://127.0.0.1"))
        no_scan.assert_not_called()

    def test_lfc_does_not_leave_a_partial_output(self):
        opener = Mock()
        opener.open.side_effect = lambda request, **_: io.BytesIO(
            b"not an image" if request.full_url.endswith("/camera.jpg") else
            fixture(request.full_url.rsplit("/", 1)[-1]))
        with tempfile.TemporaryDirectory() as dest, patch("urllib.request.build_opener", return_value=opener):
            with self.assertRaisesRegex(SystemExit, "camera.jpg"):
                MAIN(["lfc-abrufen", "192.0.2.5", dest])
            self.assertEqual(list(Path(dest).iterdir()), [])

    def test_lf1_scan_and_fetch_keep_their_original_dispatch(self):
        fake_scan, fake_download = Mock(), Mock()
        with patch.dict(MAIN.__globals__, scan=fake_scan, download=fake_download):
            MAIN(["scannen", "192.0.2.5", "."])
            fake_scan.assert_called_once_with("192.0.2.5")
            fake_download.assert_called_once_with("192.0.2.5", Path("."), lfc=False)
            fake_scan.reset_mock()
            fake_download.reset_mock()
            MAIN(["abrufen", "192.0.2.5", "."])
            fake_scan.assert_not_called()
            fake_download.assert_called_once_with("192.0.2.5", Path("."), lfc=False)


if __name__ == "__main__":
    unittest.main()
