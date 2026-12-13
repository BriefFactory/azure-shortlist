import os
import threading
import unittest
import urllib.error
import urllib.request

from server import Handler, ThreadingHTTPServer


class Tests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        threading.Thread(target=cls.server.serve_forever, daemon=True).start()

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown()
        cls.server.server_close()

    def fetch(self, path):
        try:
            with urllib.request.urlopen(
                f"http://127.0.0.1:{self.server.server_port}{path}"
            ) as r:
                return r.status, r.read()
        except urllib.error.HTTPError as e:
            return e.code, e.read()

    def tearDown(self):
        os.environ.pop("FAULT", None)

    def test_home(self):
        self.assertIn(b"Job applications", self.fetch("/")[1])

    def test_paths(self):
        self.assertEqual(404, self.fetch("/server.py")[0])

    def test_readiness(self):
        os.environ["FAULT"] = "readiness"
        self.assertEqual(503, self.fetch("/ready")[0])
        self.assertEqual(200, self.fetch("/health")[0])

    def test_regression(self):
        os.environ["FAULT"] = "homepage"
        self.assertEqual(503, self.fetch("/")[0])
        self.assertIn(b'joblab_requests_total{code="503"} 1', self.fetch("/metrics")[1])
