#!/usr/bin/env python3
"""Offline unit tests for provider/default/ai_backend_shim.py (Q17.3)."""

import importlib.util
import os
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
MODULE_PATH = os.path.join(HERE, "..", "..", "provider", "default", "ai_backend_shim.py")

spec = importlib.util.spec_from_file_location("ai_backend_shim", MODULE_PATH)
shim = importlib.util.module_from_spec(spec)
spec.loader.exec_module(shim)


class BuildBodyTest(unittest.TestCase):
    def test_core_fields_and_option_filtering(self):
        options = {
            "max_tokens": 16384,
            "request_timeout": 120,
            "reasoning": {"enabled": True, "exclude": True, "max_tokens": 4096},
            "temperature": 1.0,
            "selection_boundary": "```",
        }
        body = shim.build_body("ai-setting", [{"role": "user", "content": "x"}], options)
        self.assertEqual(body["model"], "ai-setting")
        self.assertFalse(body["stream"])
        self.assertEqual(body["max_tokens"], 16384)
        self.assertEqual(body["temperature"], 1.0)
        self.assertEqual(
            body["reasoning"], {"enabled": True, "exclude": True, "max_tokens": 4096}
        )
        # Resolver-only keys never reach the request body.
        self.assertNotIn("request_timeout", body)
        self.assertNotIn("selection_boundary", body)

    def test_sentinel_values_are_dropped(self):
        options = {"max_tokens": 0, "temperature": -1, "top_p": ""}
        body = shim.build_body("ai-setting", [], options)
        self.assertNotIn("max_tokens", body)
        self.assertNotIn("temperature", body)
        self.assertNotIn("top_p", body)

    def test_missing_options_are_tolerated(self):
        body = shim.build_body("ai-setting", [])
        self.assertEqual(body["messages"], [])
        self.assertEqual(set(body), {"model", "messages", "stream"})


class ParseResponseTest(unittest.TestCase):
    def test_returns_assistant_content(self):
        payload = {"choices": [{"message": {"content": "resolved text"}}]}
        self.assertEqual(shim.parse_response(payload), "resolved text")

    def test_rejects_empty_choices(self):
        with self.assertRaises(shim.ShimError):
            shim.parse_response({"choices": []})

    def test_rejects_missing_content(self):
        with self.assertRaises(shim.ShimError):
            shim.parse_response({"choices": [{"message": {}}]})


class FormatHttpErrorTest(unittest.TestCase):
    def test_uses_backend_message(self):
        body = '{"error": {"message": "rate limited"}}'
        self.assertEqual(
            shim.format_http_error(429, body), "AI backend HTTP 429: rate limited"
        )

    def test_falls_back_to_raw_body(self):
        self.assertEqual(
            shim.format_http_error(500, "boom"), "AI backend HTTP 500: boom"
        )


class ResolveTimeoutTest(unittest.TestCase):
    def test_numeric_and_string(self):
        self.assertEqual(shim.resolve_timeout({"request_timeout": 120}), 120.0)
        self.assertEqual(shim.resolve_timeout({"request_timeout": "90"}), 90.0)

    def test_default_and_garbage(self):
        self.assertEqual(shim.resolve_timeout({}), 20.0)
        self.assertEqual(shim.resolve_timeout({"request_timeout": "soon"}), 20.0)


class ResolveRetryOptionsTest(unittest.TestCase):
    def test_defaults_when_absent_or_empty(self):
        self.assertEqual(shim.resolve_retry_options({}), (2.0, 2.0))
        self.assertEqual(shim.resolve_retry_options({"max_retries": None, "retry_delay": ""}), (2.0, 2.0))

    def test_explicit_zero_is_honoured(self):
        self.assertEqual(shim.resolve_retry_options({"max_retries": 0, "retry_delay": 0}), (0.0, 0.0))

    def test_string_values_are_coerced(self):
        self.assertEqual(shim.resolve_retry_options({"max_retries": "3", "retry_delay": "1"}), (3.0, 1.0))

    def test_garbage_falls_back_to_defaults(self):
        self.assertEqual(shim.resolve_retry_options({"max_retries": "maybe", "retry_delay": "later"}), (2.0, 2.0))


class RetryTest(unittest.TestCase):
    @staticmethod
    def _fake(responses):
        calls = {"count": 0}

        def run(url, headers, body, timeout):
            index = min(calls["count"], len(responses) - 1)
            status, retry_after, text = responses[index]
            calls["count"] += 1
            return status, ({"retry-after": retry_after} if retry_after else {}), text

        return run, calls

    def test_retries_429_honouring_retry_after(self):
        transport, calls = self._fake([
            (429, "3", '{"error": {"message": "rate limited"}}'),
            (200, None, '{"choices": [{"message": {"content": "ok"}}]}'),
        ])
        slept = []
        logs = []
        status, text = shim.request_with_retry(
            "http://x", {}, {}, 20.0, max_retries=2, retry_delay=2.0, transport=transport, sleep=slept.append, log=lambda *a: logs.append(a)
        )
        self.assertEqual(status, 200)
        self.assertEqual(text, '{"choices": [{"message": {"content": "ok"}}]}')
        self.assertEqual(len(slept), 1)
        self.assertEqual(slept[0], 3)
        self.assertEqual(len(logs), 1)
        self.assertEqual(calls["count"], 2)

    def test_retries_5xx_until_success(self):
        transport, calls = self._fake([
            (503, None, '{"error": {"message": "unavailable"}}'),
            (500, None, '{"error": {"message": "unavailable"}}'),
            (200, None, '{"choices": [{"message": {"content": "ok"}}]}'),
        ])
        slept = []
        status, text = shim.request_with_retry(
            "http://x", {}, {}, 20.0, max_retries=2, retry_delay=1.0, transport=transport, sleep=slept.append
        )
        self.assertEqual(status, 200)
        self.assertEqual(len(slept), 2)

    def test_client_error_not_retried(self):
        transport, calls = self._fake([(400, None, '{"error": {"message": "bad"}}')])
        slept = []
        with self.assertRaises(shim.ShimError):
            shim.request_with_retry(
                "http://x", {}, {}, 20.0, max_retries=2, retry_delay=1.0, transport=transport, sleep=slept.append
            )
        self.assertEqual(len(slept), 0)
        self.assertEqual(calls["count"], 1)

    def test_gives_up_after_max_retries(self):
        transport, calls = self._fake([(429, None, '{"error": {"message": "rate limited"}}')] * 5)
        slept = []
        with self.assertRaises(shim.ShimError) as ctx:
            shim.request_with_retry(
                "http://x", {}, {}, 20.0, max_retries=2, retry_delay=1.0, transport=transport, sleep=slept.append
            )
        self.assertIn("AI backend HTTP 429", str(ctx.exception))
        self.assertEqual(calls["count"], 3)

    def test_zero_max_retries_means_no_retries(self):
        transport, calls = self._fake([(429, None, '{"error": {"message": "rate limited"}}')] * 5)
        slept = []
        with self.assertRaises(shim.ShimError) as ctx:
            shim.request_with_retry(
                "http://x", {}, {}, 20.0, max_retries=0, retry_delay=0.0, transport=transport, sleep=slept.append
            )
        self.assertIn("AI backend HTTP 429", str(ctx.exception))
        self.assertEqual(calls["count"], 1)
        self.assertEqual(len(slept), 0)

    def test_retry_is_logged_before_sleeping(self):
        transport, calls = self._fake([
            (429, "1", '{"error": {"message": "rate limited"}}'),
            (200, None, '{"choices": [{"message": {"content": "ok"}}]}'),
        ])
        slept = []
        logs = []
        status, text = shim.request_with_retry(
            "http://x", {}, {}, 20.0, max_retries=2, retry_delay=1.0, transport=transport, sleep=slept.append, log=lambda *a: logs.append(a)
        )
        self.assertEqual(status, 200)
        self.assertEqual(len(logs), 1)
        self.assertEqual(logs[0][0], 1)

    def test_past_retry_after_falls_back_to_exponential_backoff(self):
        transport, calls = self._fake([
            (429, "Thu, 01 Jan 2000 00:00:00 GMT", '{"error": {"message": "rate limited"}}'),
            (200, None, '{"choices": [{"message": {"content": "ok"}}]}'),
        ])
        slept = []
        status, text = shim.request_with_retry(
            "http://x", {}, {}, 20.0, max_retries=2, retry_delay=1.5, transport=transport, sleep=slept.append
        )
        self.assertEqual(status, 200)
        self.assertEqual(len(slept), 1)
        self.assertEqual(slept[0], 1.5)


if __name__ == "__main__":
    unittest.main()
