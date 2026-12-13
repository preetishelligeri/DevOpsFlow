"""Tiny Flask service used as the deployment target for the DevOpsFlow CI/CD pipeline."""

import os
import time

from flask import Flask, jsonify

START_TIME = time.time()


def create_app() -> Flask:
    app = Flask(__name__)

    def meta() -> dict:
        return {
            "version": os.getenv("APP_VERSION", "dev"),
            "git_sha": os.getenv("GIT_SHA", "unknown"),
            "environment": os.getenv("APP_ENV", "local"),
        }

    @app.get("/")
    def index():
        return jsonify(message="DevOpsFlow is running", **meta())

    @app.get("/health")
    def health():
        # FORCE_UNHEALTHY lets us *demonstrate* a failed deployment and the automatic rollback.
        if os.getenv("FORCE_UNHEALTHY") == "1":
            return jsonify(status="unhealthy", **meta()), 500
        return jsonify(status="ok", uptime_s=round(time.time() - START_TIME, 1), **meta())

    @app.get("/version")
    def version():
        return jsonify(**meta())

    return app


app = create_app()

if __name__ == "__main__":  # local dev only; production uses gunicorn
    app.run(host="127.0.0.1", port=8000)
