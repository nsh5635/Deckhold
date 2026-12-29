#!/usr/bin/env python3
"""Stands in for Google and Firebase while tests/net.gd runs. It keeps to their rules as far as the game needs them.

  python3 table/tests/fake_cloud.py <port>
"""
import json, re, sys, urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

saves, clock, mode = {}, [0], {"broken": ""}


class Fake(BaseHTTPRequestHandler):
    def say(self, code, body):
        out = json.dumps(body).encode()
        self.send_response(code)
        self.send_header("Content-Length", str(len(out)))
        self.end_headers()
        self.wfile.write(out)

    def wrong(self, code, message, status=""):
        self.say(code, {"error": {"code": code, "message": message, "status": status}})

    def serve(self):
        body = self.rfile.read(int(self.headers.get("Content-Length") or 0)).decode()
        url = urllib.parse.urlparse(self.path)
        ask = dict(urllib.parse.parse_qsl(url.query))
        if url.path.startswith("/mode/"):
            mode["broken"] = url.path[6:]
            return self.say(200, {})
        if mode["broken"] == "down":
            return self.wrong(503, "UNAVAILABLE")
        if url.path == "/trade":
            form = dict(urllib.parse.parse_qsl(body))
            good = form["code"] == "code/1" and len(form["code_verifier"]) == 43 and form["redirect_uri"].startswith("http://127.0.0.1:")
            return self.say(200, {"id_token": "google-anna"}) if good else self.wrong(400, "invalid_grant")
        if url.path == "/signInWithIdp":
            token = dict(urllib.parse.parse_qsl(json.loads(body)["postBody"]))
            if not token["id_token"].startswith("google-") or token["providerId"] != "google.com":
                return self.wrong(400, "INVALID_IDP_RESPONSE : no")
            name = token["id_token"][7:]
            return self.say(200, {"localId": name, "email": name + "@example.com", "idToken": "pass-" + name, "refreshToken": "again-" + name, "expiresIn": "3600"})
        if url.path == "/token":
            form = dict(urllib.parse.parse_qsl(body))
            if mode["broken"] == "locked":
                return self.wrong(400, "USER_DISABLED")
            name = form["refresh_token"][6:]
            return self.say(200, {"id_token": "pass-" + name, "refresh_token": "again-" + name, "expires_in": "3600"})
        if url.path == "/delete":
            return self.say(200, {}) if json.loads(body)["idToken"].startswith("pass-") else self.wrong(400, "INVALID_ID_TOKEN")
        got = re.fullmatch(r"/documents/(saves|saves_test)/(\w+)", url.path)
        if not got or self.headers.get("Authorization") != "Bearer pass-" + got[2]:
            return self.wrong(403, "Missing or insufficient permissions.", "PERMISSION_DENIED")
        key = got[1] + "/" + got[2]
        old = saves.get(key)
        if self.command == "GET":
            return self.say(200, old) if old else self.wrong(404, "not found", "NOT_FOUND")
        if self.command == "DELETE":
            saves.pop(key, None)
            return self.say(200, {})
        if ask.get("currentDocument.exists") == "false" and old:
            return self.wrong(409, "Document already exists", "ALREADY_EXISTS")
        if "currentDocument.updateTime" in ask and (not old or old["updateTime"] != ask["currentDocument.updateTime"]):
            return self.wrong(400, "the stored version does not match", "FAILED_PRECONDITION")
        clock[0] += 1
        saves[key] = {"fields": json.loads(body)["fields"], "updateTime": "2026-12-29T00:00:00.%06dZ" % clock[0]}
        self.say(200, saves[key])

    do_GET = do_POST = do_PATCH = do_DELETE = serve

    def log_message(self, *_):
        pass


ThreadingHTTPServer(("127.0.0.1", int(sys.argv[1])), Fake).serve_forever()
