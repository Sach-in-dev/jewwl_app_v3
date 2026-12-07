#!/usr/bin/env python3
"""Local web + sync API server for Varso (used directly and via ngrok).

Serves the compiled Flutter Web app from --web-dir and stores shared catalog,
users/sessions, enquiries, and cart activity in --data-file so both the PC
browser and Android/iOS APKs stay in sync over ngrok or LAN.
"""

from __future__ import annotations

import argparse
import functools
from http import HTTPStatus
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import re
import sys
import tempfile
import threading
from urllib.parse import unquote, urlparse

MAX_BODY_BYTES = 32 * 1024 * 1024  # 32 MB (allows CSV imports with photos)


def normalize_phone(phone: str) -> str:
    return re.sub(r"[\s\-]", "", phone or "")


class SyncStore:
    """Thread-safe JSON persistence for catalog, users, enquiries, and cart activity."""

    def __init__(self, data_file: Path) -> None:
        self._path = data_file
        self._lock = threading.Lock()
        self._state = self._load()

    def _default_state(self) -> dict:
        return {
            "catalogInitialized": False,
            "products": [],
            "categories": [],
            "users": [],
            "defaultDurationHours": 24,
            "enquiries": [],
            "cartActivity": [],
        }

    def _load(self) -> dict:
        if not self._path.exists():
            return self._default_state()
        try:
            with self._path.open("r", encoding="utf-8") as f:
                loaded = json.load(f)
            state = self._default_state()
            if isinstance(loaded, dict):
                state.update(loaded)
            return state
        except Exception as exc:
            print(f"[sync_server] Warning: failed to read {self._path}: {exc}", file=sys.stderr)
            return self._default_state()

    def _save_locked(self) -> None:
        self._path.parent.mkdir(parents=True, exist_ok=True)
        fd, tmp_name = tempfile.mkstemp(
            dir=str(self._path.parent), prefix=".varso_sync_", suffix=".tmp"
        )
        try:
            with os.fdopen(fd, "w", encoding="utf-8") as f:
                json.dump(self._state, f, ensure_ascii=False)
            os.replace(tmp_name, self._path)
        except Exception:
            if os.path.exists(tmp_name):
                os.unlink(tmp_name)
            raise

    def health(self) -> dict:
        with self._lock:
            return {
                "ok": True,
                "app": "varso",
                "catalogInitialized": bool(self._state["catalogInitialized"]),
                "productCount": len(self._state["products"]),
                "categoryCount": len(self._state["categories"]),
                "userCount": len(self._state["users"]),
                "enquiryCount": len(self._state["enquiries"]),
            }

    def get_state(self) -> dict:
        with self._lock:
            return {
                "catalogInitialized": bool(self._state["catalogInitialized"]),
                "products": list(self._state["products"]),
                "categories": list(self._state["categories"]),
                "users": list(self._state["users"]),
                "defaultDurationHours": int(self._state["defaultDurationHours"]),
                "enquiries": list(self._state["enquiries"]),
                "cartActivity": list(self._state["cartActivity"]),
            }

    def get_catalog(self) -> dict:
        with self._lock:
            return {
                "initialized": bool(self._state["catalogInitialized"]),
                "products": list(self._state["products"]),
                "categories": list(self._state["categories"]),
            }

    def set_catalog(self, products: list, categories: list) -> dict:
        with self._lock:
            self._state["catalogInitialized"] = True
            self._state["products"] = products
            self._state["categories"] = categories
            self._save_locked()
            return {
                "ok": True,
                "productCount": len(products),
                "categoryCount": len(categories),
            }

    def get_users(self) -> dict:
        with self._lock:
            return {
                "users": list(self._state["users"]),
                "defaultDurationHours": int(self._state["defaultDurationHours"]),
            }

    def register_user(self, user: dict) -> dict:
        phone = normalize_phone(user.get("phone", ""))
        if not phone:
            raise ValueError("phone is required")
        with self._lock:
            users = self._state["users"]
            if not any(normalize_phone(u.get("phone", "")) == phone for u in users):
                users.append(user)
                self._save_locked()
            return {
                "ok": True,
                "users": list(users),
                "defaultDurationHours": int(self._state["defaultDurationHours"]),
            }

    def upsert_user(self, user: dict) -> dict:
        phone = normalize_phone(user.get("phone", ""))
        if not phone:
            raise ValueError("phone is required")
        with self._lock:
            users = self._state["users"]
            idx = next(
                (i for i, u in enumerate(users) if normalize_phone(u.get("phone", "")) == phone),
                -1,
            )
            if idx == -1:
                users.append(user)
            else:
                users[idx] = user
            self._save_locked()
            return {"ok": True, "users": list(users)}

    def set_default_duration(self, hours: int) -> dict:
        with self._lock:
            self._state["defaultDurationHours"] = int(hours)
            self._save_locked()
            return {"ok": True, "defaultDurationHours": int(hours)}

    def get_enquiries(self) -> dict:
        with self._lock:
            return {"enquiries": list(self._state["enquiries"])}

    def add_enquiry(self, enquiry: dict) -> dict:
        eid = enquiry.get("id", "")
        with self._lock:
            enquiries = [e for e in self._state["enquiries"] if e.get("id") != eid]
            enquiries.insert(0, enquiry)
            self._state["enquiries"] = enquiries
            self._save_locked()
            return {"ok": True, "enquiries": list(enquiries)}

    def update_enquiry_status(self, enquiry_id: str, status: str) -> dict:
        with self._lock:
            found = False
            for e in self._state["enquiries"]:
                if e.get("id") == enquiry_id:
                    e["status"] = status
                    found = True
                    break
            if found:
                self._save_locked()
            return {"ok": found, "enquiries": list(self._state["enquiries"])}

    def get_cart_activity(self) -> dict:
        with self._lock:
            return {"activities": list(self._state["cartActivity"])}

    def add_cart_activity(self, activity: dict) -> dict:
        aid = activity.get("id", "")
        with self._lock:
            activities = [a for a in self._state["cartActivity"] if a.get("id") != aid]
            activities.insert(0, activity)
            self._state["cartActivity"] = activities[:500]
            self._save_locked()
            return {"ok": True}


class VarsoHandler(SimpleHTTPRequestHandler):
    store: SyncStore

    def __init__(self, *args, directory: str, store: SyncStore, **kwargs):
        self.store = store
        super().__init__(*args, directory=directory, **kwargs)

    def end_headers(self) -> None:
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, PUT, PATCH, OPTIONS")
        self.send_header(
            "Access-Control-Allow-Headers",
            "Content-Type, Authorization, ngrok-skip-browser-warning",
        )
        if self.path.startswith("/api/"):
            self.send_header("Cache-Control", "no-store")
        super().end_headers()

    def do_OPTIONS(self) -> None:
        self.send_response(HTTPStatus.NO_CONTENT)
        self.end_headers()

    def _send_json(self, status: int, payload: dict) -> None:
        body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def _read_json_body(self) -> dict:
        raw_len = self.headers.get("Content-Length", "0")
        length = int(raw_len)
        if length <= 0 or length > MAX_BODY_BYTES:
            raise ValueError("Invalid request body length")
        raw = self.rfile.read(length)
        data = json.loads(raw.decode("utf-8"))
        if not isinstance(data, dict):
            raise ValueError("JSON body must be an object")
        return data

    def do_GET(self) -> None:
        path = urlparse(self.path).path
        if path == "/api/health":
            self._send_json(HTTPStatus.OK, self.store.health())
        elif path == "/api/state":
            self._send_json(HTTPStatus.OK, self.store.get_state())
        elif path == "/api/catalog":
            self._send_json(HTTPStatus.OK, self.store.get_catalog())
        elif path == "/api/users":
            self._send_json(HTTPStatus.OK, self.store.get_users())
        elif path == "/api/enquiries":
            self._send_json(HTTPStatus.OK, self.store.get_enquiries())
        elif path == "/api/cart-activity":
            self._send_json(HTTPStatus.OK, self.store.get_cart_activity())
        elif path.startswith("/api/"):
            self._send_json(HTTPStatus.NOT_FOUND, {"error": "Not found"})
        else:
            super().do_GET()

    def do_PUT(self) -> None:
        path = urlparse(self.path).path
        try:
            data = self._read_json_body()
            if path == "/api/catalog":
                products = data.get("products")
                categories = data.get("categories")
                if not isinstance(products, list) or not isinstance(categories, list):
                    raise ValueError("products and categories must be lists")
                self._send_json(HTTPStatus.OK, self.store.set_catalog(products, categories))
            elif path == "/api/settings":
                hours = int(data.get("defaultDurationHours", 24))
                self._send_json(HTTPStatus.OK, self.store.set_default_duration(hours))
            else:
                self._send_json(HTTPStatus.NOT_FOUND, {"error": "Not found"})
        except Exception as exc:
            self._send_json(HTTPStatus.BAD_REQUEST, {"error": str(exc)})

    def do_POST(self) -> None:
        path = urlparse(self.path).path
        try:
            data = self._read_json_body()
            if path == "/api/users/register":
                self._send_json(HTTPStatus.OK, self.store.register_user(data))
            elif path == "/api/users/upsert":
                self._send_json(HTTPStatus.OK, self.store.upsert_user(data))
            elif path == "/api/enquiries":
                self._send_json(HTTPStatus.OK, self.store.add_enquiry(data))
            elif path == "/api/cart-activity":
                self._send_json(HTTPStatus.OK, self.store.add_cart_activity(data))
            else:
                self._send_json(HTTPStatus.NOT_FOUND, {"error": "Not found"})
        except Exception as exc:
            self._send_json(HTTPStatus.BAD_REQUEST, {"error": str(exc)})

    def do_PATCH(self) -> None:
        path = urlparse(self.path).path
        try:
            data = self._read_json_body()
            if path.startswith("/api/enquiries/"):
                enquiry_id = unquote(path[len("/api/enquiries/"):])
                status = str(data.get("status", "Pending"))
                self._send_json(
                    HTTPStatus.OK, self.store.update_enquiry_status(enquiry_id, status)
                )
            else:
                self._send_json(HTTPStatus.NOT_FOUND, {"error": "Not found"})
        except Exception as exc:
            self._send_json(HTTPStatus.BAD_REQUEST, {"error": str(exc)})


def create_server(
    host: str, port: int, web_dir: str, data_file: str
) -> ThreadingHTTPServer:
    store = SyncStore(Path(data_file))
    handler = functools.partial(VarsoHandler, directory=web_dir, store=store)
    return ThreadingHTTPServer((host, port), handler)


def main() -> None:
    parser = argparse.ArgumentParser(description="Varso web + sync server")
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=8080)
    parser.add_argument("--web-dir", default="build/web")
    parser.add_argument("--data-file", default="data/varso_sync_data.json")
    args = parser.parse_args()

    server = create_server(args.host, args.port, args.web_dir, args.data_file)
    print(
        f"Varso sync server listening on http://{args.host}:{args.port} "
        f"(web: {args.web_dir}, data: {args.data_file})",
        flush=True,
    )
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
