#!/usr/bin/env python3
"""Sync config-managed MCP servers into a Hermes or OpenHands guest.

Reads misc/mcp/mcp.json (placeholders only) plus a secrets JSON file. Writes
resolved URL servers into the guest config and prunes names this helper
previously recorded. Hand-configured servers that were never recorded stay.
playwright and helium-browser stay owned by configure-browser-mcp.sh.

Run inside the guest by tools/incus/utils/sync-managed-mcp.sh. The summary on
stdout names servers and skip reasons. It does not print URLs or header values.
"""

from __future__ import annotations

import json
import os
import re
import sys
from pathlib import Path

BROWSER_NAMES = {"playwright", "helium-browser"}
NAME_RE = re.compile(r"^[A-Za-z0-9_-]+$")
LOCAL_URL_RE = re.compile(
    r"^https?://(?:localhost|127\.0\.0\.1|0\.0\.0\.0|\[::1\])(?::|/|$)",
    re.IGNORECASE,
)
VAR_RE = re.compile(r"\$\{([A-Za-z_][A-Za-z0-9_]*)\}")

ROLES = {
    "hermes": {
        "config": "/root/.hermes/config.yaml",
        "origin": "/root/.hermes/.config-mcp-origin",
        "key": "mcp_servers",
        "format": "yaml",
    },
    "openhands": {
        "config": "/root/.openhands/mcp.json",
        "origin": "/root/.openhands/.config-mcp-origin",
        "key": "mcpServers",
        "format": "json",
    },
}

ORIGIN_HEADER = (
    "# Managed by config tools/incus/utils/sync-managed-mcp.sh\n"
    "# Names here were synced from misc/mcp/mcp.json.\n"
    "# A name that leaves the managed set is deleted on the next sync.\n"
    "# Servers never listed here are left alone.\n"
)


def lookup(env, name):
    value = env.get(name)
    if not isinstance(value, str) or value == "":
        return None
    return value


def missing_vars(value, env, found=None):
    if found is None:
        found = []
    if isinstance(value, str):
        for match in VAR_RE.finditer(value):
            var = match.group(1)
            if lookup(env, var) is None and var not in found:
                found.append(var)
    elif isinstance(value, list):
        for item in value:
            missing_vars(item, env, found)
    elif isinstance(value, dict):
        for item in value.values():
            missing_vars(item, env, found)
    return found


def expand(value, env):
    if isinstance(value, str):
        def repl(match):
            found = lookup(env, match.group(1))
            if found is None:
                raise KeyError(match.group(1))
            return found

        return VAR_RE.sub(repl, value)
    if isinstance(value, list):
        return [expand(item, env) for item in value]
    if isinstance(value, dict):
        return {key: expand(item, env) for key, item in value.items()}
    return value


def skip(name, reason, skipped):
    skipped.append({"name": name, "reason": reason})


def build_guest_payload(canonical, secrets):
    """Return upsert, eligible, blocked, and skipped.

    eligible: catalog names this sync owns (including ones missing a secret).
    blocked: subset of eligible that must not be written this run.
    upsert: servers to write. Secrets are already expanded.
    """
    if not isinstance(canonical, dict):
        raise SystemExit("canonical MCP catalog is not an object")
    servers = canonical.get("mcpServers")
    if not isinstance(servers, dict):
        raise SystemExit("canonical MCP catalog has no mcpServers object")
    if not isinstance(secrets, dict):
        raise SystemExit("MCP secrets file is not an object")

    upsert = {}
    eligible = []
    blocked = []
    skipped = []

    for name, server in servers.items():
        if not isinstance(name, str) or not NAME_RE.match(name):
            skip(name, "invalid name", skipped)
            continue
        if name in BROWSER_NAMES:
            skip(name, "browser MCP is owned by configure-browser-mcp.sh", skipped)
            continue
        if not isinstance(server, dict):
            skip(name, "server entry is not an object", skipped)
            continue
        if server.get("enabled") is False:
            skip(name, "disabled", skipped)
            continue
        if server.get("command"):
            skip(name, "stdio command is host-local", skipped)
            continue
        url = server.get("url")
        if not isinstance(url, str) or url == "":
            skip(name, "no url", skipped)
            continue
        if LOCAL_URL_RE.match(url):
            skip(name, "localhost url is not reachable from the guest", skipped)
            continue
        headers = server.get("headers")
        if headers is not None:
            if not isinstance(headers, dict):
                skip(name, "headers is not an object", skipped)
                continue
            if any(not isinstance(value, str) for value in headers.values()):
                skip(name, "header value is not a string", skipped)
                continue
        scanned = {"url": url}
        if headers:
            scanned["headers"] = headers
        missing = missing_vars(scanned, secrets)
        eligible.append(name)
        if missing:
            blocked.append(name)
            rendered = ", ".join("${" + var + "}" for var in missing)
            skip(name, f"unresolved {rendered}", skipped)
            continue
        spec = {"url": expand(url, secrets)}
        if LOCAL_URL_RE.match(spec["url"]):
            eligible.pop()
            skip(name, "localhost url is not reachable from the guest", skipped)
            continue
        if headers:
            spec["headers"] = expand(headers, secrets)
        upsert[name] = spec

    eligible.sort()
    blocked.sort()
    return {
        "upsert": upsert,
        "eligible": eligible,
        "blocked": blocked,
        "skipped": skipped,
    }


def stable(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":"))


def apply_managed(doc, key, payload, origin):
    """Merge payload into doc[key]. Never deletes browser servers or unknown names."""
    if not isinstance(doc, dict):
        raise SystemExit("guest MCP config is not an object")
    current = doc.get(key)
    if current is None:
        current = {}
    if not isinstance(current, dict):
        raise SystemExit(f"refusing to edit {key}: not an object")
    servers = dict(current)
    origin_set = set(origin)
    eligible = set(payload["eligible"])
    blocked = set(payload["blocked"])

    pruned = []
    for name in sorted(origin_set):
        if name in BROWSER_NAMES or not NAME_RE.match(name):
            continue
        if name in eligible:
            continue
        pruned.append(name)
        servers.pop(name, None)

    written = []
    for name, spec in payload["upsert"].items():
        if name in BROWSER_NAMES:
            continue
        if servers.get(name) != spec:
            servers[name] = spec
            written.append(name)

    retained = sorted(name for name in payload["blocked"] if name in origin_set)
    owned = [
        name
        for name in payload["eligible"]
        if name not in blocked or name in origin_set
    ]
    owned.sort()
    written.sort()

    if servers == {} and key not in doc:
        new_doc = dict(doc)
        config_changed = False
    else:
        new_doc = dict(doc)
        new_doc[key] = servers
        config_changed = stable(current) != stable(servers)

    origin_changed = owned != sorted(origin_set)
    return {
        "doc": new_doc,
        "origin": owned,
        "pruned": pruned,
        "written": written,
        "retained": retained,
        "config_changed": config_changed,
        "origin_changed": origin_changed,
    }


def parse_origin(text):
    names = []
    for line in text.splitlines():
        line = line.split("#", 1)[0].strip()
        if line:
            names.append(line)
    return names


def format_origin(names):
    body = "".join(f"{name}\n" for name in sorted(set(names)))
    return ORIGIN_HEADER + body


def load_json(path, what):
    file = Path(path)
    if not file.exists():
        return {}
    try:
        loaded = json.loads(file.read_text())
    except json.JSONDecodeError as exc:
        raise SystemExit(f"{what} is not valid JSON: {file}") from exc
    if not isinstance(loaded, dict):
        raise SystemExit(f"{what} is not an object: {file}")
    return loaded


def load_config(path, fmt):
    file = Path(path)
    if not file.exists() or not file.read_text().strip():
        return {}
    if fmt == "json":
        try:
            loaded = json.loads(file.read_text())
        except json.JSONDecodeError as exc:
            raise SystemExit(f"guest MCP config is not valid JSON: {file}") from exc
    elif fmt == "yaml":
        import yaml

        loaded = yaml.safe_load(file.read_text())
    else:
        raise SystemExit(f"unknown config format: {fmt}")
    if loaded is None:
        return {}
    if not isinstance(loaded, dict):
        raise SystemExit(f"refusing to edit guest MCP config: {file} is not a mapping")
    return loaded


def save_config(path, doc, fmt):
    file = Path(path)
    file.parent.mkdir(parents=True, exist_ok=True)
    if fmt == "json":
        file.write_text(json.dumps(doc, indent=2) + "\n")
    elif fmt == "yaml":
        import yaml

        file.write_text(yaml.safe_dump(doc, sort_keys=False))
    else:
        raise SystemExit(f"unknown config format: {fmt}")
    file.chmod(0o600)


def load_origin(path):
    file = Path(path)
    if not file.exists():
        return []
    return parse_origin(file.read_text())


def save_origin(path, names):
    file = Path(path)
    file.parent.mkdir(parents=True, exist_ok=True)
    file.write_text(format_origin(names))
    file.chmod(0o644)


def sync_mcp(role, canonical, secrets, config_path, origin_path):
    spec = ROLES[role]
    payload = build_guest_payload(canonical, secrets)
    doc = load_config(config_path, spec["format"])
    origin = load_origin(origin_path)
    applied = apply_managed(doc, spec["key"], payload, origin)
    if applied["config_changed"]:
        save_config(config_path, applied["doc"], spec["format"])
    if applied["origin_changed"] or not Path(origin_path).exists():
        save_origin(origin_path, applied["origin"])
        applied["origin_changed"] = True
    applied["skipped"] = payload["skipped"]
    return applied


def role_paths(role):
    if role not in ROLES:
        raise SystemExit(f"Unknown role: {role}")
    spec = dict(ROLES[role])
    if os.environ.get("GUEST_MCP_CONFIG"):
        spec["config"] = os.environ["GUEST_MCP_CONFIG"]
    if os.environ.get("GUEST_MCP_ORIGIN"):
        spec["origin"] = os.environ["GUEST_MCP_ORIGIN"]
    return spec


def print_result(result):
    for item in result["skipped"]:
        print(f"note: skip {item['name']}: {item['reason']}")
    if result["retained"]:
        print("retained: " + ", ".join(result["retained"]))
    if result["written"]:
        print("wrote: " + ", ".join(result["written"]))
    if result["pruned"]:
        print("pruned: " + ", ".join(result["pruned"]))
    if not result["config_changed"] and not result["pruned"]:
        print("MCP servers already match the managed catalog")


def main(argv):
    if len(argv) != 2 or argv[1] not in ROLES:
        raise SystemExit("usage: guest_mcp.py hermes|openhands")
    role = argv[1]
    canonical = load_json(
        os.environ.get("MCP_CANONICAL_FILE", "/tmp/config-mcp-canonical.json"),
        "canonical MCP catalog",
    )
    secrets = load_json(
        os.environ.get("MCP_SECRETS_FILE", "/tmp/config-mcp-secrets.json"),
        "MCP secrets",
    )
    overlay = load_json(
        os.environ.get("MCP_OVERLAY_FILE", "/tmp/config-mcp-overlay.json"),
        "MCP secret overlay",
    )
    paths = role_paths(role)
    result = sync_mcp(role, canonical, {**secrets, **overlay}, paths["config"], paths["origin"])
    print_result(result)


if __name__ == "__main__":
    main(sys.argv)
