"""Slack glue for the pipeline. Deterministic; no model involved.

1. Mentions. The model writes "BATON ▶ @UX". In Slack that is plain text and notifies nobody.
   On BATON, HOLD and QUESTION lines, "@Handle" is replaced with a real "<@ID>" mention.

2. Hold routing. When a HOLD message carries a GitHub issue URL, a comment is added to that
   issue recording which Slack thread and which agent are waiting. The "hold closed"
   workflow reads it to wake the agent up in the right thread.

Settings live in config.json next to this file, written by scripts/setup-agents.sh:
  {"mentions": {"UX": "U…"}, "self": "U…", "github_token_file": "/path/github.env"}
Only acts on replies delivered through Slack.
"""
import json
import logging
import re
import urllib.request
from pathlib import Path

log = logging.getLogger(__name__)
_CONFIG = Path(__file__).parent / "config.json"
_LINE = re.compile(r"^[\s*_>`]*(BATON|HOLD|QUESTION)\b")
_HOLD = re.compile(r"^[\s*_>`]*HOLD\b", re.MULTILINE)
_ISSUE = re.compile(r"https://github\.com/([\w.-]+/[\w.-]+)/issues/(\d+)")


def _config():
    try:
        return json.loads(_CONFIG.read_text(encoding="utf-8"))
    except Exception:
        return {}


def convert(text, mentions):
    """Return text with handles turned into mentions, or None when nothing changed."""
    if not text or not mentions:
        return None
    names = sorted(mentions, key=len, reverse=True)
    target = re.compile(
        r"`?(?<![<\w])@(" + "|".join(re.escape(n) for n in names) + r")(?![\w])`?",
        re.IGNORECASE,
    )
    by_name = {n.lower(): mentions[n] for n in names}
    ids = "|".join(re.escape(i) for i in set(mentions.values()))
    ticked = re.compile(r"`(<@(?:" + ids + r")>)`")
    out = []
    for line in text.split("\n"):
        if _LINE.match(line):
            line = target.sub(lambda m: "<@%s>" % by_name[m.group(1).lower()], line)
            line = ticked.sub(r"\1", line)
        out.append(line)
    new = "\n".join(out)
    return new if new != text else None


def _session(name):
    try:
        from gateway.session_context import get_session_env
        return get_session_env(name, "") or ""
    except Exception:
        return ""


def _link_hold(text, cfg):
    """Record the waiting Slack thread on the hold issue."""
    if not _HOLD.search(text):
        return
    m = _ISSUE.search(text)
    if not m:
        return
    channel, thread = _session("HERMES_SESSION_CHAT_ID"), _session("HERMES_SESSION_THREAD_ID")
    if not (channel and thread and cfg.get("self")):
        log.warning("slack-mentions: hold not linked (channel=%r thread=%r)", channel, thread)
        return
    token = ""
    for line in Path(cfg.get("github_token_file", "")).read_text().splitlines():
        if line.startswith("GH_TOKEN="):
            token = line.split("=", 1)[1].strip()
    body = (
        "Slack thread linked: the agent will be notified there when this issue is closed.\n"
        "<!-- pipeline-route channel=%s thread=%s agent=%s -->" % (channel, thread, cfg["self"])
    )
    req = urllib.request.Request(
        "https://api.github.com/repos/%s/issues/%s/comments" % (m.group(1), m.group(2)),
        data=json.dumps({"body": body}).encode(),
        headers={"Authorization": "Bearer " + token, "Accept": "application/vnd.github+json",
                 "User-Agent": "pipeline-slack-mentions"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=20) as r:
        log.info("slack-mentions: hold %s#%s linked to thread %s (HTTP %s)",
                 m.group(1), m.group(2), thread, r.status)


def _hook(response_text="", platform="", **kwargs):
    if "slack" not in str(platform or "").lower():
        return None
    cfg = _config()
    try:
        _link_hold(response_text or "", cfg)
    except Exception as e:  # never block the reply
        log.warning("slack-mentions: could not link hold: %s", e)
    return convert(response_text, cfg.get("mentions") or {})


def register(ctx):
    # hold_stream: the message is only sent once converted. Editing it later would not notify.
    ctx.register_hook("transform_llm_output", _hook, hold_stream=True)
