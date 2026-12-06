#!/usr/bin/env python3
"""Sync config-managed MCP servers into a Hermes or OpenHands guest.

Reads misc/mcp/mcp.json (placeholders only) plus a secrets JSON file. Writes
resolved URL servers into the guest config and prunes names this helper
previously recorded. Hand-configured servers that were never recorded stay.
playwright and helium-browser stay owned by configure-browser-mcp.sh.

Hermes writes the shared file /etc/hermes/config.yaml. Hermes merges that file
over every profile, so one mcp_servers map is what every profile loads. Servers
that exist only in a profile config are copied in first, then those profile
copies are removed. A catalog `oauth` object with no headers becomes Hermes
`auth: oauth`. The same servers become OpenHands `auth.strategy: oauth2` in
settings.json. Extra keys Hermes stores on a server (enabled, tool filters,
and an auth value the catalog does not set) stay when the catalog updates the
URL.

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
        "config": "/etc/hermes/config.yaml",
        "origin": "/etc/hermes/.config-mcp-origin",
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
        elif isinstance(server.get("oauth"), dict):
            spec["auth"] = "oauth"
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
        # Catalog entries are url, optional headers, and auth: oauth when the
        # catalog has an oauth object. Hermes keeps enabled and tool filters.
        # OpenHands mcp.json stays url + headers; settings.json carries oauth2.
        existing = servers.get(name)
        stored = dict(spec)
        if key == "mcpServers":
            stored.pop("auth", None)
        if isinstance(existing, dict):
            merged = dict(existing)
            merged.update(stored)
        else:
            merged = dict(stored)
        if existing != merged:
            servers[name] = merged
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


def hermes_profile_configs():
    """Default profile plus each named profile. These files do not inherit each other."""
    paths = []
    default = Path("/root/.hermes/config.yaml")
    if default.is_file():
        paths.append(default)
    root = Path("/root/.hermes/profiles")
    if root.is_dir():
        for child in sorted(root.iterdir()):
            config = child / "config.yaml"
            if child.is_dir() and child.name != ".deleted" and config.is_file():
                paths.append(config)
    return paths


def fold_mcp_servers(managed_doc, profile_docs):
    """Copy profile-only MCP servers into the shared map.

    The shared entry wins when both sides have the same name. Returns the
    updated managed document and profile documents with mcp_servers removed.
    """
    if not isinstance(managed_doc, dict):
        raise SystemExit("managed Hermes config is not an object")
    servers = managed_doc.get("mcp_servers")
    if servers is None:
        servers = {}
    if not isinstance(servers, dict):
        raise SystemExit("refusing to edit mcp_servers: not an object")
    servers = dict(servers)
    stripped = []
    for doc in profile_docs:
        if not isinstance(doc, dict):
            raise SystemExit("Hermes profile config is not an object")
        current = doc.get("mcp_servers")
        if isinstance(current, dict):
            for name, spec in current.items():
                if name not in servers and isinstance(spec, dict):
                    servers[name] = dict(spec)
        elif current is not None:
            raise SystemExit("refusing to fold mcp_servers: not an object")
        kept = dict(doc)
        kept.pop("mcp_servers", None)
        stripped.append(kept)
    updated = dict(managed_doc)
    if servers or "mcp_servers" in managed_doc:
        updated["mcp_servers"] = servers
    return updated, stripped


def fold_profile_mcp_into(managed_path):
    """Move hand-added profile servers into the shared Hermes file."""
    paths = hermes_profile_configs()
    if not paths:
        return
    managed = load_config(managed_path, "yaml")
    docs = [load_config(path, "yaml") for path in paths]
    folded, _stripped = fold_mcp_servers(managed, docs)
    if stable(managed.get("mcp_servers")) != stable(folded.get("mcp_servers")):
        save_config(managed_path, folded, "yaml")


def strip_profile_mcp():
    """Drop per-profile mcp_servers now that the shared file is the source."""
    import yaml

    for path in hermes_profile_configs():
        doc = load_config(path, "yaml")
        if "mcp_servers" not in doc:
            continue
        mode = path.stat().st_mode & 0o777
        kept = dict(doc)
        kept.pop("mcp_servers", None)
        path.write_text(yaml.safe_dump(kept, sort_keys=False))
        path.chmod(mode)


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
    applied["oauth_servers"] = sorted(
        name for name, spec in payload["upsert"].items() if spec.get("auth") == "oauth"
    )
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


OPENHANDS_SETTINGS = "/root/.openhands/settings.json"


def openhands_mcp_entry(spec):
    """Cursor-style {url, headers} to the settings.json mcp_config shape."""
    if not isinstance(spec, dict) or not isinstance(spec.get("url"), str) or spec["url"] == "":
        raise SystemExit("OpenHands MCP entry is missing a url")
    entry = {
        "url": spec["url"],
        "transport": "http",
        "enabled": True,
        "auth": {"strategy": "none"},
    }
    headers = spec.get("headers") or {}
    if not headers:
        return entry
    if not isinstance(headers, dict):
        raise SystemExit("OpenHands MCP headers are not an object")
    authorization = None
    rest = {}
    for key, value in headers.items():
        if not isinstance(key, str) or not isinstance(value, str):
            raise SystemExit("OpenHands MCP header is not a string")
        if key.lower() == "authorization":
            authorization = value
        else:
            rest[key] = value
    if authorization and not rest and authorization.lower().startswith("bearer "):
        entry["auth"] = {"strategy": "bearer", "value": authorization.split(" ", 1)[1]}
    else:
        combined = dict(rest)
        if authorization:
            combined["Authorization"] = authorization
        entry["auth"] = {"strategy": "header", "headers": combined}
    return entry


def project_openhands_mcp_config(current, mcp_servers, pruned, oauth_servers=()):
    """Mirror mcp.json into the UI map. Names we did not write stay put.

    oauth_servers are catalog names whose settings auth is oauth2. An existing
    oauth2 object on the same URL is kept, including its token state.
    """
    if current is None:
        current = {}
    if not isinstance(current, dict):
        raise SystemExit("OpenHands mcp_config is not an object")
    if not isinstance(mcp_servers, dict):
        raise SystemExit("OpenHands mcpServers is not an object")
    merged = dict(current)
    oauth_names = set(oauth_servers)
    for name in pruned:
        merged.pop(name, None)
    for name, spec in mcp_servers.items():
        existing = merged.get(name)
        projected = openhands_mcp_entry(spec)
        if name in oauth_names and projected["auth"].get("strategy") == "none":
            projected["auth"] = {"strategy": "oauth2"}
        if isinstance(existing, dict):
            auth = existing.get("auth")
            if (
                isinstance(auth, dict)
                and auth.get("strategy") == "oauth2"
                and existing.get("url") == projected["url"]
            ):
                projected["auth"] = auth
            if existing.get("url") == projected["url"] and "enabled" in existing:
                projected["enabled"] = existing["enabled"]
        merged[name] = projected
    return merged


def write_openhands_settings(mcp_servers, pruned, oauth_servers=()):
    path = Path(os.environ.get("OPENHANDS_SETTINGS", OPENHANDS_SETTINGS))
    if not path.is_file():
        print("note: OpenHands settings.json not found; the UI list was not updated")
        return
    settings = json.loads(path.read_text())
    if not isinstance(settings, dict):
        raise SystemExit("OpenHands settings.json is not an object")
    agent = settings.get("agent_settings")
    if not isinstance(agent, dict):
        raise SystemExit("OpenHands settings.json has no agent_settings object")
    updated = project_openhands_mcp_config(
        agent.get("mcp_config"), mcp_servers, pruned, oauth_servers
    )
    if stable(agent.get("mcp_config")) == stable(updated):
        return
    agent["mcp_config"] = updated
    settings["agent_settings"] = agent
    mode = path.stat().st_mode & 0o777
    path.write_text(json.dumps(settings, indent=2) + "\n")
    path.chmod(mode)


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
    if role == "hermes":
        fold_profile_mcp_into(paths["config"])
    result = sync_mcp(role, canonical, {**secrets, **overlay}, paths["config"], paths["origin"])
    if role == "hermes":
        strip_profile_mcp()
    if role == "openhands":
        write_openhands_settings(
            result["doc"].get("mcpServers") or {},
            result["pruned"],
            result.get("oauth_servers") or [],
        )
    print_result(result)


if __name__ == "__main__":
    main(sys.argv)
