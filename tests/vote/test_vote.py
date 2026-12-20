import json
from unittest.mock import Mock

import pytest
import app as vote_app


def test_voting_page():
    client = vote_app.app.test_client()

    response = client.get("/")

    assert response.status_code == 200
    assert "voter_id=" in response.headers.get("Set-Cookie", "")


@pytest.mark.parametrize("choice", ["a", "b"])
def test_vote_submission(monkeypatch, choice):
    redis_mock = Mock()

    monkeypatch.setattr(
        vote_app,
        "get_redis",
        lambda: redis_mock
    )

    client = vote_app.app.test_client()

    response = client.post(
        "/",
        data={"vote": choice}
    )

    assert response.status_code == 200

    redis_mock.rpush.assert_called_once()

    queue, message = redis_mock.rpush.call_args.args

    assert queue == "votes"

    data = json.loads(message)

    assert data["vote"] == choice
    assert data["voter_id"]
