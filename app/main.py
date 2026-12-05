"""A tiny web API that runs on AWS Lambda behind a function URL.

Lambda calls handler(event, context) for every request. `event` describes
the request (path, query string...). We return a dict that Lambda turns
into the HTTP response: a status code, headers and a body.
"""
import json
import os

MESSAGE = "Hello from the NVIT CI/CD lab - version 2!"


def handler(event, context):
    """Route each request by its path."""
    path = event.get("rawPath", "/")

    if path == "/":
        return _response(200, {
            "message": MESSAGE,
            # Lambda sets this for us: the version number serving the request
            "version": os.environ.get("AWS_LAMBDA_FUNCTION_VERSION", "local"),
        })

    if path == "/health":
        return _response(200, {"status": "ok"})

    if path == "/greet":
        # Read ?name=... from the query string; default to "friend"
        query = event.get("queryStringParameters") or {}
        name = query.get("name", "friend")
        return _response(200, {"greeting": f"Hello, {name}!"})

    return _response(404, {"error": f"not found: {path}"})


def _response(status_code, body):
    """Build the response format a Lambda function URL expects."""
    return {
        "statusCode": status_code,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(body),
    }
