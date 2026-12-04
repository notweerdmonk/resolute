#!/usr/bin/env python3
# MIT License

# Copyright (c) 2026 notweerdmonk

# Permission is hereby granted, free of charge, to any person obtaining a copy
# of this software and associated documentation files (the "Software"), to deal
# in the Software without restriction, including without limitation the rights
# to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
# copies of the Software, and to permit persons to whom the Software is
# furnished to do so, subject to the following conditions:

# The above copyright notice and this permission notice shall be included in all
# copies or substantial portions of the Software.

# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
# IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
# FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
# AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
# LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
# OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
# SOFTWARE.

"""Standalone AI backend shim for resolute.

Reads a JSON request on stdin and prints the assistant replacement text on
stdout. Uses only the Python standard library. Two transports are available:

  python  -- urllib.request (default)
  curl    -- the curl executable (--transport curl)

The request shape is:

  {
    "endpoint_url": "https://...",
    "api_key": "...",
    "model": "...",
    "messages": [{"role": "system"|"user", "content": "..."}],
    "options": {"max_tokens": 16384, "request_timeout": 120, ...}
  }

Exit status is 0 on success and non-zero on failure. Error messages go to
stderr in the shapes the resolver recognises:

  AI backend HTTP <code>: <message>
  AI backend network error: <reason>
  AI backend request timed out after <seconds> seconds
"""

from __future__ import annotations

import argparse
import datetime
import email.utils
import json
import os
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request

# Options copied into the request body. Resolver-only keys such as
# request_timeout are deliberately excluded.
BODY_OPTION_KEYS = (
    "temperature",
    "max_tokens",
    "max_completion_tokens",
    "top_p",
    "seed",
    "stop",
    "frequency_penalty",
    "presence_penalty",
    "logit_bias",
    "reasoning",
)


class ShimError(Exception):
    """Backend failure with a user-facing message."""


def build_body(model, messages, options=None):
    """Build the chat-completions body from the shim request."""
    options = options or {}
    body = {"model": model, "messages": messages, "stream": False}
    for key in BODY_OPTION_KEYS:
        if key not in options:
            continue
        value = options[key]
        if value is None or value == "":
            continue
        if key in ("temperature", "max_tokens", "max_completion_tokens") and value == -1:
            continue
        if key == "max_tokens" and value == 0:
            continue
        body[key] = value
    return body


def parse_response(payload):
    """Return the first assistant message's content."""
    choices = payload.get("choices") or []
    if not choices:
        raise ShimError("AI backend response contained no choices")
    message = choices[0].get("message") or {}
    content = message.get("content")
    if not content:
        raise ShimError("AI backend response contained no assistant content")
    return content


def format_http_error(status, body):
    """Format an HTTP error, preferring the backend's own message."""
    message = body
    try:
        parsed = json.loads(body)
        message = ((parsed.get("error") or {}).get("message")) or body
    except (ValueError, AttributeError):
        pass
    return "AI backend HTTP {}: {}".format(status, str(message).strip())


def request_python(url, headers, body, timeout):
    """POST via urllib. Returns (status, headers, body text)."""
    data = json.dumps(body).encode("utf-8")
    request = urllib.request.Request(url, data=data, headers=headers, method="POST")
    try:
        with urllib.request.urlopen(request, timeout=timeout) as response:
            return (
                response.status,
                {k.lower(): v for k, v in response.headers.items()},
                response.read().decode("utf-8", errors="replace"),
            )
    except urllib.error.HTTPError as error:
        return (
            error.code,
            {k.lower(): v for k, v in error.headers.items()},
            error.read().decode("utf-8", errors="replace"),
        )
    except urllib.error.URLError as error:
        raise ShimError("AI backend network error: {}".format(error.reason))
    except TimeoutError:
        raise ShimError(
            "AI backend request timed out after {} seconds".format(timeout)
        )


def _read_file(path):
    with open(path, "r", encoding="utf-8") as handle:
        return handle.read()


def _parse_curl_headers(text):
    headers = {}
    for line in text.splitlines():
        if ":" in line and not line[:1].isspace():
            name, value = line.split(":", 1)
            headers[name.strip().lower()] = value.strip()
    return headers


def request_curl(url, headers, body, timeout):
    """POST via curl. Returns (status, headers, body text)."""
    with tempfile.TemporaryDirectory() as tmpdir:
        header_path = os.path.join(tmpdir, "headers")
        out_path = os.path.join(tmpdir, "out")
        command = [
            "curl",
            "-sS",
            "-D",
            header_path,
            "-o",
            out_path,
            "--max-time",
            str(timeout),
            "-X",
            "POST",
            url,
        ]
        for name, value in headers.items():
            command.extend(["-H", "{}: {}".format(name, value)])
        command.extend(["--data-binary", "@-"])
        try:
            result = subprocess.run(
                command,
                input=json.dumps(body).encode("utf-8"),
                capture_output=True,
                timeout=timeout + 5,
            )
        except FileNotFoundError:
            raise ShimError("AI backend network error: curl executable not found")
        except subprocess.TimeoutExpired:
            raise ShimError(
                "AI backend request timed out after {} seconds".format(timeout)
            )
        if result.returncode != 0:
            stderr = result.stderr.decode("utf-8", errors="replace").strip()
            raise ShimError(
                "AI backend network error: {}".format(
                    stderr or "curl exited with status {}".format(result.returncode)
                )
            )
        return (
            _parse_curl_status(_read_file(header_path)),
            _parse_curl_headers(_read_file(header_path)),
            _read_file(out_path),
        )


def _parse_curl_status(header_text):
    status = 0
    for line in header_text.splitlines():
        if not line.startswith("HTTP/"):
            continue
        parts = line.split()
        try:
            status = int(parts[1])
        except (IndexError, ValueError):
            status = 0
    return status


def resolve_timeout(options):
    """Read request_timeout from the options, tolerating strings."""
    try:
        return float(options.get("request_timeout") or 20)
    except (TypeError, ValueError):
        return 20.0


def resolve_retry_options(options):
    """Read retry knobs from the options, tolerating strings.

    An explicit zero is honoured (no retries / no backoff); only absent or
    empty values fall back to the defaults, so a resolved zero from the
    resolver is not silently replaced by the default.
    """
    max_retries = options.get("max_retries")
    retry_delay = options.get("retry_delay")
    try:
        resolved_max_retries = float(2 if max_retries in (None, "") else max_retries)
        resolved_retry_delay = float(2.0 if retry_delay in (None, "") else retry_delay)
    except (TypeError, ValueError):
        return 2.0, 2.0
    return resolved_max_retries, resolved_retry_delay


def retry_after_seconds(headers, default):
    """Honour the Retry-After header (seconds or HTTP-date)."""
    value = (headers or {}).get("retry-after")
    if value is None:
        return default
    value = str(value).strip()
    if not value:
        return default
    try:
        seconds = float(value)
        if seconds >= 0:
            return seconds
    except ValueError:
        pass
    try:
        when = email.utils.parsedate_to_datetime(value)
        if when is None:
            return default
        delta = when - datetime.datetime.now(datetime.timezone.utc)
        elapsed = delta.total_seconds()
        if elapsed < 0:
            # A past timestamp must not mean "retry immediately"; back off.
            return default
        return max(0.0, elapsed)
    except (TypeError, ValueError, OverflowError):
        return default


def request_with_retry(
    url, headers, body, timeout, max_retries=2, retry_delay=2.0, transport=None, sleep=time.sleep, log=None
):
    """Retry transient backend faults (HTTP 429 / 5xx) honouring Retry-After."""
    transport = transport or request_python
    attempts = 0
    logger = log if log is not None else (
        lambda delay, message: print("AI backend retrying after {}s: {}".format(delay, message), file=sys.stderr)
    )
    while True:
        status, response_headers, text = transport(url, headers, body, timeout)
        if status < 200 or status >= 300:
            retryable = status == 429 or status >= 500
            if not retryable or attempts >= max_retries:
                raise ShimError(format_http_error(status, text))
            delay = retry_after_seconds(response_headers, retry_delay * (2 ** attempts))
            message = format_http_error(status, text)
            logger(delay, message)
            sleep(delay)
            attempts += 1
        else:
            return status, text


def main(argv=None):
    parser = argparse.ArgumentParser(
        description="AI backend shim for resolute"
    )
    parser.add_argument(
        "--transport",
        choices=("python", "curl"),
        default="python",
        help="HTTP transport to use (default: python)",
    )
    args = parser.parse_args(argv)

    try:
        request = json.loads(sys.stdin.read())
    except ValueError:
        print("AI backend request error: invalid JSON on stdin", file=sys.stderr)
        return 1

    endpoint = request.get("endpoint_url") or ""
    api_key = request.get("api_key") or ""
    model = request.get("model") or ""
    messages = request.get("messages") or []
    options = request.get("options") or {}

    if not endpoint or not model or not messages:
        print(
            "AI backend request error: endpoint_url, model and messages are required",
            file=sys.stderr,
        )
        return 1

    headers = {
        "Content-Type": "application/json",
        "Authorization": "Bearer " + api_key,
    }
    body = build_body(model, messages, options)
    timeout = resolve_timeout(options)

    try:
        transport = request_curl if args.transport == "curl" else request_python
        max_retries, retry_delay = resolve_retry_options(options)
        status, text = request_with_retry(
            endpoint,
            headers,
            body,
            timeout,
            max_retries=max_retries,
            retry_delay=retry_delay,
            transport=transport,
        )
        if status < 200 or status >= 300:
            raise ShimError(format_http_error(status, text))
        content = parse_response(json.loads(text))
    except ShimError as error:
        print(str(error), file=sys.stderr)
        return 1
    except ValueError:
        print("AI backend response error: invalid JSON", file=sys.stderr)
        return 1

    sys.stdout.write(content)
    return 0


if __name__ == "__main__":
    sys.exit(main())
