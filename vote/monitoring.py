import os
import time

from flask import g, request, Response

from prometheus_client import (
    Counter,
    Histogram,
    CollectorRegistry,
    REGISTRY,
    multiprocess,
    generate_latest,
    CONTENT_TYPE_LATEST
)


REQUEST_COUNT = Counter(
    "vote_http_requests_total",
    "Total HTTP requests",
    ["method", "status"]
)

REQUEST_DURATION = Histogram(
    "vote_http_request_duration_seconds",
    "HTTP request processing duration",
    ["method"]
)


def setup_metrics(app):

    @app.before_request
    def start_timer():
        if (
            request.path != "/metrics"
            and not request.user_agent.string.startswith("kube-probe/")
        ):
            g.metrics_start = time.perf_counter()

    @app.after_request
    def record_metrics(response):
        start = getattr(g, "metrics_start", None)

        if start is not None:
            duration = time.perf_counter() - start

            REQUEST_COUNT.labels(
                request.method,
                str(response.status_code)
            ).inc()

            REQUEST_DURATION.labels(
                request.method
            ).observe(duration)

        return response

    @app.route("/metrics")
    def metrics_endpoint():

        if os.getenv("PROMETHEUS_MULTIPROC_DIR"):
            registry = CollectorRegistry()
            multiprocess.MultiProcessCollector(registry)
        else:
            registry = REGISTRY

        return Response(
            generate_latest(registry),
            content_type=CONTENT_TYPE_LATEST
        )
