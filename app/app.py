"""Notes API deployed on EC2 behind Nginx (academic project, 2024).

GET  /api/health        -> instance info, used by the load balancer / health checks
GET  /api/notes         -> list notes
POST /api/notes         -> {"text": "..."} create a note
Data is stored in SQLite on the instance (data/notes.db).
"""
import json
import os
import socket
import sqlite3
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

DB = os.environ.get("NOTES_DB", "/opt/notes-api/data/notes.db")
PORT = int(os.environ.get("PORT", 8000))


def db():
    os.makedirs(os.path.dirname(DB), exist_ok=True)
    conn = sqlite3.connect(DB)
    conn.execute("CREATE TABLE IF NOT EXISTS notes (id INTEGER PRIMARY KEY, text TEXT NOT NULL, created TEXT)")
    return conn


class Handler(BaseHTTPRequestHandler):
    def _json(self, code, data):
        body = json.dumps(data).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if self.path == "/api/health":
            return self._json(200, {"status": "ok", "host": socket.gethostname(),
                                    "time": datetime.now(timezone.utc).isoformat()})
        if self.path == "/api/notes":
            with db() as c:
                rows = c.execute("SELECT id, text, created FROM notes ORDER BY id DESC").fetchall()
            return self._json(200, [{"id": r[0], "text": r[1], "created": r[2]} for r in rows])
        self._json(404, {"error": "not found"})

    def do_POST(self):
        if self.path != "/api/notes":
            return self._json(404, {"error": "not found"})
        try:
            data = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))) or b"{}")
            text = str(data["text"]).strip()
            if not text or len(text) > 500:
                raise ValueError
        except (ValueError, KeyError, json.JSONDecodeError):
            return self._json(400, {"error": "send {\"text\": \"1-500 characters\"}"})
        with db() as c:
            cur = c.execute("INSERT INTO notes (text, created) VALUES (?, ?)",
                            (text, datetime.now(timezone.utc).isoformat()))
        self._json(201, {"id": cur.lastrowid, "text": text})


if __name__ == "__main__":
    print(f"Notes API on 127.0.0.1:{PORT}", flush=True)
    ThreadingHTTPServer(("127.0.0.1", PORT), Handler).serve_forever()
