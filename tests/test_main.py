"""Unit tests: call the handler with a fake event, check the response."""
import json

from app.main import handler


def call(path, query=None):
    """Simulate a request to the function URL and return (status, body)."""
    event = {"rawPath": path, "queryStringParameters": query}
    response = handler(event, None)
    return response["statusCode"], json.loads(response["body"])


def test_home_returns_message():
    status, body = call("/")
    assert status == 200
    assert body["message"].startswith("Hello")


def test_health_is_ok():
    status, body = call("/health")
    assert status == 200
    assert body == {"status": "ok"}


def test_unknown_path_is_404():
    status, _ = call("/nope")
    assert status == 404
