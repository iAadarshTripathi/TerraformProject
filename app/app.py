"""CloudNova Sample Application for Centralized Logging & Monitoring (UC09)."""

from datetime import datetime, timezone
import json
import logging
import os
import socket
import time
from typing import Optional

from flask import Flask, g, jsonify, request
from werkzeug.exceptions import HTTPException

LOG_FILE_PATH = os.environ.get("APP_LOG_FILE", "/var/log/cloudnova/app.log")
SERVICE_NAME = os.environ.get("SERVICE_NAME", "cloudnova-flask-app")

app = Flask(__name__)


def _build_logger() -> logging.Logger:
    """Configure a single-line JSON logger writing to file and stdout."""
    logger = logging.getLogger("cloudnova")
    logger.setLevel(logging.INFO)
    logger.propagate = False

    if logger.handlers:
        return logger

    formatter = logging.Formatter("%(message)s")

    stream_handler = logging.StreamHandler()
    stream_handler.setFormatter(formatter)
    logger.addHandler(stream_handler)

    try:
        log_dir = os.path.dirname(LOG_FILE_PATH)
        if log_dir:
            os.makedirs(log_dir, exist_ok=True)
        file_handler = logging.FileHandler(LOG_FILE_PATH)
        file_handler.setFormatter(formatter)
        logger.addHandler(file_handler)
    except OSError as exc:
        logger.warning(
            json.dumps(
                {
                    "timestamp": datetime.now(timezone.utc).isoformat(),
                    "level": "WARNING",
                    "path": "startup",
                    "status_code": 0,
                    "latency_ms": 0.0,
                    "message": f"Unable to open log file {LOG_FILE_PATH}: {exc}",
                }
            )
        )

    return logger


app_logger = _build_logger()


def _write_request_log(status_code: int, message: str, error: Optional[str] = None) -> None:
    """Emit a structured JSON log line for CloudWatch Logs and metric filters."""
    start_time = getattr(g, "request_start_time", time.perf_counter())
    latency_ms = round((time.perf_counter() - start_time) * 1000.0, 2)

    if status_code >= 500:
        level = "ERROR"
    elif status_code >= 400:
        level = "WARNING"
    else:
        level = "INFO"

    payload = {
        "timestamp": datetime.now(timezone.utc).isoformat(),
        "service": SERVICE_NAME,
        "host": socket.gethostname(),
        "level": level,
        "method": request.method,
        "path": request.path,
        "status_code": int(status_code),
        "latency_ms": latency_ms,
        "remote_addr": request.headers.get("X-Forwarded-For", request.remote_addr),
        "message": message,
    }
    if error:
        payload["error"] = error

    log_line = json.dumps(payload)
    if status_code >= 500:
        app_logger.error(log_line)
    elif status_code >= 400:
        app_logger.warning(log_line)
    else:
        app_logger.info(log_line)


@app.before_request
def start_timer() -> None:
    """Record high-resolution request start time."""
    g.request_start_time = time.perf_counter()
    g.request_error_logged = False


@app.after_request
def log_response(response):
    """Log every completed HTTP response unless already logged by an error handler."""
    if not getattr(g, "request_error_logged", False):
        _write_request_log(
            status_code=response.status_code,
            message="HTTP request processed",
        )
    return response


@app.route("/", methods=["GET"])
def home():
    """Application landing page with quick links for demonstration."""
    html = """<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>CloudNova Observability App</title>
  <style>
    body { font-family: Arial, sans-serif; max-width: 720px; margin: 48px auto; padding: 0 20px; background: #0f172a; color: #e2e8f0; }
    .card { background: #1e293b; border: 1px solid #334155; border-radius: 10px; padding: 24px; }
    h1 { margin-top: 0; color: #38bdf8; }
    a { color: #7dd3fc; text-decoration: none; font-weight: bold; }
    a:hover { text-decoration: underline; }
    li { margin: 10px 0; }
    code { background: #0f172a; padding: 2px 6px; border-radius: 4px; color: #f8fafc; }
  </style>
</head>
<body>
  <div class="card">
    <h1>CloudNova – Centralized Logging &amp; Monitoring (UC09)</h1>
    <p>Sample Python Flask application streaming structured JSON logs to Amazon CloudWatch Logs.</p>
    <ul>
      <li><a href="/">GET /</a> – Application overview</li>
      <li><a href="/health">GET /health</a> – Service health check (<code>200 OK</code>)</li>
      <li><a href="/error">GET /error</a> – Simulate internal failure (<code>500 Internal Server Error</code>)</li>
      <li><a href="/slow?ms=800">GET /slow?ms=800</a> – Simulate high request latency</li>
    </ul>
  </div>
</body>
</html>"""
    return html, 200


@app.route("/health", methods=["GET"])
def health():
    """Health check endpoint returning JSON status."""
    return (
        jsonify(
            {
                "status": "healthy",
                "service": SERVICE_NAME,
                "timestamp": datetime.now(timezone.utc).isoformat(),
            }
        ),
        200,
    )


@app.route("/error", methods=["GET"])
def simulate_error():
    """Deliberately raise an error to test CloudWatch 5xx metric filters and alarms."""
    raise RuntimeError("Simulated application failure triggered via /error endpoint")


@app.route("/slow", methods=["GET"])
def simulate_slow():
    """Deliberately sleep for a bounded duration to test latency monitoring."""
    try:
        delay_ms = int(request.args.get("ms", "800"))
    except ValueError:
        delay_ms = 800
    delay_ms = max(50, min(delay_ms, 5000))
    time.sleep(delay_ms / 1000.0)
    return (
        jsonify(
            {
                "status": "ok",
                "simulated_delay_ms": delay_ms,
                "message": "Slow response simulation completed",
            }
        ),
        200,
    )


@app.errorhandler(Exception)
def handle_exception(exc: Exception):
    """Log unhandled exceptions accurately (preserving 4xx HTTP errors vs 500s)."""
    g.request_error_logged = True
    if isinstance(exc, HTTPException):
        code = exc.code or 500
        _write_request_log(
            status_code=code,
            message=exc.name,
            error=exc.description,
        )
        return (
            jsonify(
                {
                    "status": "error",
                    "code": code,
                    "message": exc.description,
                }
            ),
            code,
        )

    _write_request_log(
        status_code=500,
        message="Unhandled application exception",
        error=str(exc),
    )
    return (
        jsonify(
            {
                "status": "error",
                "code": 500,
                "message": "Internal server error simulated for CloudWatch observability",
                "detail": str(exc),
            }
        ),
        500,
    )


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)
