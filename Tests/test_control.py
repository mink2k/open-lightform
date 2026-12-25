import socket
import sys
import threading
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'Resources/LF1Tools'))
import control


class ControlTest(unittest.TestCase):
    # Bytes wie im Mitschnitt von Lightform Creator.
    def test_messages(self):
        self.assertEqual(control.message('play', request_id=14).hex(), '080e1206d2c7c1d10c00')
        self.assertEqual(control.message('pause', request_id=47).hex(), '082f1206f2f7d7c80500')
        self.assertEqual(control.message('stop', request_id=50).hex(), '08321205bae1ba6000')
        self.assertEqual(control.message('slide', 1, 17).hex(), '0811120c92ddd9d30706a0e4d49c0801')
        self.assertEqual(control.message('slide', 0, 42).hex(), '082a120692ddd9d30700')

    def exchange(self, reply):
        server = socket.create_server(('127.0.0.1', 0))
        data = b'\x00' + len(reply).to_bytes(4, 'big') + reply

        def serve():
            conn, _ = server.accept()
            with conn:
                conn.recv(65535)
                conn.sendall(control.frame(4, 0, 0) + control.frame(0, 0, 1, data))
                conn.shutdown(socket.SHUT_WR)
                while conn.recv(65535):
                    pass

        thread = threading.Thread(target=serve, daemon=True)
        thread.start()
        try:
            control.send('127.0.0.1', 'stop', port=server.getsockname()[1], timeout=2)
        finally:
            thread.join(3)
            server.close()

    def test_confirmed(self):
        self.exchange(bytes.fromhex('08e8071a05bae1ba6000'))

    def test_unconfirmed(self):
        with self.assertRaises(ValueError):
            self.exchange(bytes.fromhex('08010a00'))


if __name__ == '__main__':
    unittest.main()
