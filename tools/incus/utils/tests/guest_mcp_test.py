#!/usr/bin/env python3
"""Unit tests for guest MCP payload selection and prune. No Incus."""

import importlib.util
import json
import os
import tempfile
import unittest
from pathlib import Path

import yaml

MODULE_PATH = Path(__file__).resolve().parents[1] / "guest_mcp.py"
REPO_MCP = Path(__file__).resolve().parents[4] / "misc" / "mcp" / "mcp.json"

spec = importlib.util.spec_from_file_location("guest_mcp", MODULE_PATH)
guest_mcp = importlib.util.module_from_spec(spec)
spec.loader.exec_module(guest_mcp)


def catalog(servers):
    return {"mcpServers": servers}


class PayloadTests(unittest.TestCase):
    def test_public_url_is_upserted_and_host_local_entries_are_not(self):
        payload = guest_mcp.build_guest_payload(
            catalog(
                {
                    "astro-docs": {"url": "https://mcp.docs.astro.build/mcp", "description": "docs"},
                    "playwright": {"command": "manage-browser", "args": ["mcp", "stdio"]},
                    "helium-browser": {"url": "http://10.0.100.1:8931/mcp"},
                    "DbFlux": {"command": "dbflux", "args": ["mcp"]},
                    "coverlttr-dev": {"url": "http://localhost:5181/mcp"},
                    "loopback": {"url": "http://127.0.0.1:9/mcp"},
                    "figma": {"url": "https://mcp.figma.com/mcp", "enabled": False},
                    "twenty-crm": {
                        "url": "https://twenty.enesbala.com/mcp",
                        "headers": {"Authorization": "Bearer ${TWENTY_MCP_TOKEN}"},
                    },
                }
            ),
            {},
        )
        self.assertEqual(list(payload["upsert"]), ["astro-docs"])
        self.assertEqual(payload["upsert"]["astro-docs"], {"url": "https://mcp.docs.astro.build/mcp"})
        self.assertIn("twenty-crm", payload["eligible"])
        self.assertIn("twenty-crm", payload["blocked"])
        self.assertNotIn("twenty-crm", payload["upsert"])
        skipped = {item["name"] for item in payload["skipped"]}
        self.assertTrue(
            {"playwright", "helium-browser", "DbFlux", "coverlttr-dev", "loopback", "figma", "twenty-crm"}
            <= skipped
        )
        self.assertNotIn("${", json.dumps(payload["upsert"]))

    def test_secret_expands_into_headers_and_not_into_skip_reasons(self):
        payload = guest_mcp.build_guest_payload(
            catalog(
                {
                    "twenty-crm": {
                        "url": "https://twenty.enesbala.com/mcp",
                        "headers": {"Authorization": "Bearer ${TWENTY_MCP_TOKEN}"},
                        "oauth": {"clientName": "ignored"},
                    }
                }
            ),
            {"TWENTY_MCP_TOKEN": "test-token"},
        )
        self.assertEqual(
            payload["upsert"]["twenty-crm"]["headers"]["Authorization"],
            "Bearer test-token",
        )
        self.assertNotIn("auth", payload["upsert"]["twenty-crm"])
        self.assertNotIn("test-token", json.dumps(payload["skipped"]))

    def test_real_catalog_matches_the_guest_filter(self):
        canonical = json.loads(REPO_MCP.read_text())
        payload = guest_mcp.build_guest_payload(canonical, {})
        upsert = set(payload["upsert"])
        blocked = set(payload["blocked"])
        skipped = {item["name"]: item["reason"] for item in payload["skipped"]}
        self.assertIn("astro-docs", upsert)
        self.assertIn("3dassets", upsert)
        self.assertIn("elevenlabs", upsert)
        self.assertIn("twenty-crm", blocked)
        self.assertIn("penpot", blocked)
        self.assertIn("Refero", blocked)
        self.assertNotIn("playwright", payload["eligible"])
        self.assertNotIn("DbFlux", payload["eligible"])
        self.assertNotIn("hypruse", payload["eligible"])
        self.assertNotIn("blender", payload["eligible"])
        self.assertNotIn("coverlttr-dev", payload["eligible"])
        self.assertNotIn("inngest-dev", payload["eligible"])
        self.assertNotIn("figma", payload["eligible"])
        self.assertIn("configure-browser-mcp.sh", skipped["playwright"])
        self.assertNotIn("${", json.dumps(payload["upsert"]))
        oauth = {
            "axiom",
            "brandfetch",
            "cloudflare",
            "coverlttr",
            "elevenlabs",
            "heygen",
            "higgsfield",
            "openseo",
            "Polar",
            "synthesia",
            "treg",
        }
        self.assertTrue(oauth <= upsert)
        for name in oauth:
            self.assertEqual(payload["upsert"][name].get("auth"), "oauth", name)
        for name in ("astro-docs", "3dassets"):
            self.assertNotIn("auth", payload["upsert"][name])


class ApplyTests(unittest.TestCase):
    def test_prune_removes_only_recorded_names(self):
        doc = {
            "mcpServers": {
                "playwright": {"url": "http://10.0.100.1:8931/mcp"},
                "handmade": {"url": "https://handmade.test/mcp"},
                "retired": {"url": "https://retired.test/mcp"},
            },
            "other": True,
        }
        payload = guest_mcp.build_guest_payload(
            catalog({"astro-docs": {"url": "https://mcp.docs.astro.build/mcp"}}),
            {},
        )
        applied = guest_mcp.apply_managed(doc, "mcpServers", payload, ["retired", "playwright"])
        servers = applied["doc"]["mcpServers"]
        self.assertEqual(servers["playwright"]["url"], "http://10.0.100.1:8931/mcp")
        self.assertEqual(servers["handmade"]["url"], "https://handmade.test/mcp")
        self.assertNotIn("retired", servers)
        self.assertEqual(applied["pruned"], ["retired"])
        self.assertEqual(applied["origin"], ["astro-docs"])
        self.assertNotIn("playwright", applied["origin"])
        self.assertTrue(applied["doc"]["other"])

    def test_missing_secret_keeps_a_previous_entry_and_does_not_claim_a_new_one(self):
        payload = guest_mcp.build_guest_payload(
            catalog(
                {
                    "twenty-crm": {
                        "url": "https://twenty.enesbala.com/mcp",
                        "headers": {"Authorization": "Bearer ${TWENTY_MCP_TOKEN}"},
                    }
                }
            ),
            {},
        )
        existing = {
            "mcpServers": {
                "twenty-crm": {
                    "url": "https://twenty.enesbala.com/mcp",
                    "headers": {"Authorization": "Bearer already-there"},
                }
            }
        }
        kept = guest_mcp.apply_managed(existing, "mcpServers", payload, ["twenty-crm"])
        self.assertEqual(
            kept["doc"]["mcpServers"]["twenty-crm"]["headers"]["Authorization"],
            "Bearer already-there",
        )
        self.assertEqual(kept["retained"], ["twenty-crm"])
        self.assertEqual(kept["origin"], ["twenty-crm"])
        self.assertEqual(kept["written"], [])

        fresh = guest_mcp.apply_managed({"mcpServers": {}}, "mcpServers", payload, [])
        self.assertNotIn("twenty-crm", fresh["doc"]["mcpServers"])
        self.assertEqual(fresh["origin"], [])

    def test_catalog_update_keeps_hermes_server_fields(self):
        payload = guest_mcp.build_guest_payload(
            catalog({"cloudflare": {"url": "https://mcp.cloudflare.com/mcp"}}),
            {},
        )
        applied = guest_mcp.apply_managed(
            {
                "mcp_servers": {
                    "cloudflare": {
                        "url": "https://old.example/mcp",
                        "auth": "oauth",
                        "enabled": False,
                        "tools": {"exclude": ["a", "b"]},
                    }
                }
            },
            "mcp_servers",
            payload,
            [],
        )
        server = applied["doc"]["mcp_servers"]["cloudflare"]
        self.assertEqual(server["url"], "https://mcp.cloudflare.com/mcp")
        self.assertEqual(server["auth"], "oauth")
        self.assertFalse(server["enabled"])
        self.assertEqual(server["tools"]["exclude"], ["a", "b"])
        self.assertEqual(applied["written"], ["cloudflare"])

    def test_fold_copies_hand_servers_and_strips_profiles(self):
        managed, stripped = guest_mcp.fold_mcp_servers(
            {"mcp_servers": {"openseo": {"url": "https://openseo.enesbala.com/mcp", "auth": "oauth"}}},
            [
                {
                    "browser": {"inactivity_timeout": 120},
                    "mcp_servers": {
                        "openseo": {},
                        "Twenty": {"url": "https://twenty.enesbala.com/mcp"},
                        "playwright": {"url": "http://10.0.100.1:8931/mcp"},
                    },
                }
            ],
        )
        servers = managed["mcp_servers"]
        self.assertEqual(servers["openseo"]["auth"], "oauth")
        self.assertEqual(servers["Twenty"]["url"], "https://twenty.enesbala.com/mcp")
        self.assertIn("playwright", servers)
        self.assertNotIn("mcp_servers", stripped[0])
        self.assertEqual(stripped[0]["browser"]["inactivity_timeout"], 120)

    def test_disabled_server_is_pruned_when_it_was_synced(self):
        payload = guest_mcp.build_guest_payload(
            catalog({"figma": {"url": "https://mcp.figma.com/mcp", "enabled": False}}),
            {},
        )
        applied = guest_mcp.apply_managed(
            {"mcp_servers": {"figma": {"url": "https://mcp.figma.com/mcp"}}},
            "mcp_servers",
            payload,
            ["figma"],
        )
        self.assertNotIn("figma", applied["doc"]["mcp_servers"])
        self.assertEqual(applied["pruned"], ["figma"])

    def test_oauth_catalog_sets_hermes_auth_and_keeps_enabled(self):
        payload = guest_mcp.build_guest_payload(
            catalog({"synthesia": {"url": "https://mcp.synthesia.io/mcp", "oauth": {}}}),
            {},
        )
        applied = guest_mcp.apply_managed(
            {
                "mcp_servers": {
                    "synthesia": {
                        "url": "https://mcp.synthesia.io/mcp",
                        "enabled": False,
                        "tools": {"exclude": ["render"]},
                    }
                }
            },
            "mcp_servers",
            payload,
            [],
        )
        server = applied["doc"]["mcp_servers"]["synthesia"]
        self.assertEqual(server["auth"], "oauth")
        self.assertFalse(server["enabled"])
        self.assertEqual(server["tools"]["exclude"], ["render"])

    def test_openhands_file_does_not_store_the_hermes_auth_string(self):
        payload = guest_mcp.build_guest_payload(
            catalog({"synthesia": {"url": "https://mcp.synthesia.io/mcp", "oauth": {}}}),
            {},
        )
        applied = guest_mcp.apply_managed(
            {"mcpServers": {}},
            "mcpServers",
            payload,
            [],
        )
        self.assertEqual(
            applied["doc"]["mcpServers"]["synthesia"],
            {"url": "https://mcp.synthesia.io/mcp"},
        )


class OpenHandsSettingsTests(unittest.TestCase):
    def test_bearer_header_becomes_bearer_auth_and_unknown_servers_stay(self):
        projected = guest_mcp.project_openhands_mcp_config(
            {
                "github": {
                    "url": "https://api.githubcopilot.com/mcp/",
                    "transport": "http",
                    "enabled": True,
                    "auth": {"strategy": "api_key", "value": "keep-me"},
                }
            },
            {
                "astro-docs": {"url": "https://mcp.docs.astro.build/mcp"},
                "twenty-crm": {
                    "url": "https://twenty.enesbala.com/mcp",
                    "headers": {"Authorization": "Bearer test-token"},
                },
            },
            [],
        )
        self.assertEqual(projected["github"]["auth"]["value"], "keep-me")
        self.assertEqual(projected["astro-docs"]["auth"], {"strategy": "none"})
        self.assertEqual(projected["astro-docs"]["transport"], "http")
        self.assertEqual(projected["twenty-crm"]["auth"]["value"], "test-token")
        self.assertNotIn("test-token", json.dumps(projected["astro-docs"]))

    def test_prune_drops_a_managed_name_and_keeps_oauth_on_the_same_url(self):
        projected = guest_mcp.project_openhands_mcp_config(
            {
                "retired": {"url": "https://retired.test/mcp", "transport": "http"},
                "cloudflare": {
                    "url": "https://mcp.cloudflare.com/mcp",
                    "transport": "http",
                    "enabled": False,
                    "auth": {"strategy": "oauth2", "state": {"ok": True}},
                },
            },
            {"cloudflare": {"url": "https://mcp.cloudflare.com/mcp"}},
            ["retired"],
        )
        self.assertNotIn("retired", projected)
        self.assertEqual(projected["cloudflare"]["auth"]["strategy"], "oauth2")
        self.assertEqual(projected["cloudflare"]["auth"]["state"], {"ok": True})
        self.assertFalse(projected["cloudflare"]["enabled"])

    def test_catalog_oauth_becomes_oauth2_without_wiping_a_finished_login(self):
        projected = guest_mcp.project_openhands_mcp_config(
            {
                "synthesia": {
                    "url": "https://mcp.synthesia.io/mcp",
                    "transport": "http",
                    "enabled": True,
                    "auth": {"strategy": "none"},
                },
                "heygen": {
                    "url": "https://mcp.heygen.com/mcp/v1/",
                    "transport": "http",
                    "enabled": True,
                    "auth": {"strategy": "oauth2", "state": {"token": "keep"}},
                },
            },
            {
                "synthesia": {"url": "https://mcp.synthesia.io/mcp"},
                "heygen": {"url": "https://mcp.heygen.com/mcp/v1/"},
                "astro-docs": {"url": "https://mcp.docs.astro.build/mcp"},
            },
            [],
            ["synthesia", "heygen"],
        )
        self.assertEqual(projected["synthesia"]["auth"], {"strategy": "oauth2"})
        self.assertEqual(projected["heygen"]["auth"]["state"], {"token": "keep"})
        self.assertEqual(projected["astro-docs"]["auth"], {"strategy": "none"})


class FileSyncTests(unittest.TestCase):
    def test_openhands_json_round_trip_is_idempotent(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            config = root / "mcp.json"
            origin = root / ".config-mcp-origin"
            config.write_text(
                json.dumps(
                    {
                        "mcpServers": {"playwright": {"url": "http://10.0.100.1:8931/mcp"}},
                        "note": "keep",
                    },
                    indent=2,
                )
                + "\n"
            )
            canonical = catalog({"astro-docs": {"url": "https://mcp.docs.astro.build/mcp"}})
            first = guest_mcp.sync_mcp("openhands", canonical, {}, config, origin)
            self.assertEqual(first["written"], ["astro-docs"])
            saved = json.loads(config.read_text())
            self.assertEqual(saved["mcpServers"]["playwright"]["url"], "http://10.0.100.1:8931/mcp")
            self.assertEqual(saved["note"], "keep")
            self.assertEqual(config.stat().st_mode & 0o777, 0o600)
            self.assertIn("astro-docs", origin.read_text())
            second = guest_mcp.sync_mcp("openhands", canonical, {}, config, origin)
            self.assertEqual(second["written"], [])
            self.assertEqual(second["pruned"], [])
            self.assertFalse(second["config_changed"])

    def test_real_catalog_writes_oauth_for_both_guests(self):
        canonical = json.loads(REPO_MCP.read_text())
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            hermes_config = root / "config.yaml"
            hermes_origin = root / "hermes-origin"
            hermes = guest_mcp.sync_mcp("hermes", canonical, {}, hermes_config, hermes_origin)
            hermes_servers = yaml.safe_load(hermes_config.read_text())["mcp_servers"]
            self.assertEqual(hermes_servers["synthesia"]["auth"], "oauth")
            self.assertEqual(hermes_servers["elevenlabs"]["auth"], "oauth")
            self.assertNotIn("auth", hermes_servers["astro-docs"])
            self.assertNotIn("headers", hermes_servers["synthesia"])
            self.assertIn("synthesia", hermes["oauth_servers"])

            oh_config = root / "mcp.json"
            oh_origin = root / "oh-origin"
            settings = root / "settings.json"
            settings.write_text(
                json.dumps(
                    {
                        "agent_settings": {
                            "mcp_config": {
                                "heygen": {
                                    "url": "https://mcp.heygen.com/mcp/v1/",
                                    "transport": "http",
                                    "enabled": True,
                                    "auth": {"strategy": "oauth2", "state": {"ok": True}},
                                }
                            }
                        }
                    }
                )
                + "\n"
            )
            os_environ = os.environ.get("OPENHANDS_SETTINGS")
            os.environ["OPENHANDS_SETTINGS"] = str(settings)
            try:
                openhands = guest_mcp.sync_mcp("openhands", canonical, {}, oh_config, oh_origin)
                guest_mcp.write_openhands_settings(
                    openhands["doc"]["mcpServers"],
                    openhands["pruned"],
                    openhands["oauth_servers"],
                )
            finally:
                if os_environ is None:
                    os.environ.pop("OPENHANDS_SETTINGS", None)
                else:
                    os.environ["OPENHANDS_SETTINGS"] = os_environ
            saved = json.loads(oh_config.read_text())["mcpServers"]
            self.assertEqual(saved["synthesia"], {"url": "https://mcp.synthesia.io/mcp"})
            self.assertNotIn("auth", saved["synthesia"])
            ui = json.loads(settings.read_text())["agent_settings"]["mcp_config"]
            self.assertEqual(ui["synthesia"]["auth"], {"strategy": "oauth2"})
            self.assertEqual(ui["heygen"]["auth"]["state"], {"ok": True})
            self.assertEqual(ui["astro-docs"]["auth"], {"strategy": "none"})
            self.assertNotIn("twenty-crm", saved)

    def test_hermes_yaml_keeps_browser_settings(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            config = root / "config.yaml"
            origin = root / ".config-mcp-origin"
            config.write_text(
                yaml.safe_dump(
                    {
                        "browser": {"backend": "off"},
                        "agent": {"disabled_toolsets": ["browser"]},
                        "mcp_servers": {
                            "playwright": {"url": "http://10.0.100.1:8931/mcp"},
                            "retired": {"url": "https://retired.test/mcp"},
                        },
                    },
                    sort_keys=False,
                )
            )
            origin.write_text(guest_mcp.format_origin(["retired"]))
            canonical = catalog({"astro-docs": {"url": "https://mcp.docs.astro.build/mcp"}})
            guest_mcp.sync_mcp("hermes", canonical, {}, config, origin)
            loaded = yaml.safe_load(config.read_text())
            self.assertEqual(loaded["browser"]["backend"], "off")
            self.assertEqual(loaded["agent"]["disabled_toolsets"], ["browser"])
            self.assertEqual(loaded["mcp_servers"]["playwright"]["url"], "http://10.0.100.1:8931/mcp")
            self.assertNotIn("retired", loaded["mcp_servers"])
            self.assertIn("astro-docs", loaded["mcp_servers"])
            self.assertEqual(config.stat().st_mode & 0o777, 0o600)

    def test_refuses_a_non_object_config_without_rewriting_it(self):
        with tempfile.TemporaryDirectory() as tmp:
            config = Path(tmp) / "mcp.json"
            origin = Path(tmp) / "origin"
            config.write_text("[]\n")
            before = config.read_text()
            with self.assertRaises(SystemExit):
                guest_mcp.sync_mcp(
                    "openhands",
                    catalog({"astro-docs": {"url": "https://mcp.docs.astro.build/mcp"}}),
                    {},
                    config,
                    origin,
                )
            self.assertEqual(config.read_text(), before)
            self.assertFalse(origin.exists())


if __name__ == "__main__":
    unittest.main()
