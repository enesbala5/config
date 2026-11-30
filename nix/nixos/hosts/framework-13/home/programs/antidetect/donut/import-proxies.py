"""Add missing proxies from the Agenix CSV to Donut's local API."""

import csv
import getpass
import http.client
import json
import os
import sys
import warnings


def settings_key(settings):
    return (
        settings["proxy_type"], settings["host"], settings["port"],
        settings.get("username") or None, settings.get("password") or None,
    )


def read_proxies(path):
    with open(path, encoding="utf-8-sig", newline="") as file:
        rows = csv.DictReader(file, strict=True)
        required = {"protocol", "host", "port", "username", "password"}
        if not required.issubset(rows.fieldnames or []):
            raise ValueError("Expected CSV columns: protocol, host, port, username, password.")
        for row in rows:
            if None in row or any(row[field] is None for field in required):
                raise ValueError(f"Wrong field count at CSV line {rows.line_num}.")
            protocol, host, port = (row[field].strip() for field in ("protocol", "host", "port"))
            if not protocol or not host or not port.isdecimal() or not 1 <= int(port) <= 65535:
                raise ValueError(f"Invalid protocol, host, or port at CSV line {rows.line_num}.")
            exit_ip = (row.get("exit_ip") or "").strip()
            details = ", ".join(
                value for field in ("city", "location", "asn")
                if (value := (row.get(field) or "").strip())
            )
            label = exit_ip or f"{host}:{port}"
            yield {
                "name": f"{label} - {details}" if details else label,
                "proxy_settings": {
                    "proxy_type": protocol.lower(),
                    "host": host,
                    "port": int(port),
                    "username": row["username"] or None,
                    "password": row["password"] or None,
                },
            }


def request(method, token, payload=None):
    # Connect directly; never forward credentials through a proxy or redirect.
    connection = http.client.HTTPConnection("127.0.0.1", 10108, timeout=10)
    try:
        connection.request(
            method, "/v1/proxies",
            body=json.dumps(payload) if payload is not None else None,
            headers={"Authorization": f"Bearer {token}", "Content-Type": "application/json"},
        )
        response = connection.getresponse()
        if response.status != 200:
            raise ValueError(f"Donut {method} /v1/proxies returned HTTP {response.status}.")
        if method == "GET":
            return json.load(response)
    except (OSError, http.client.HTTPException):
        raise ValueError("Cannot reach Donut's local API at 127.0.0.1:10108.") from None
    finally:
        connection.close()


def main():
    if sys.argv[1:] == ["--help"]:
        print("Usage: donut-import-proxies (reads $PROXIES; prompts for $DONUT_API_TOKEN if unset)")
        return
    if sys.argv[1:]:
        raise ValueError("Unexpected arguments. See donut-import-proxies --help.")
    try:
        proxies = list(read_proxies(os.environ["PROXIES"]))
    except (OSError, KeyError, UnicodeError, csv.Error):
        raise ValueError("Could not read $PROXIES as a UTF-8 CSV file.") from None
    if not proxies:
        raise ValueError("The proxy CSV has no entries.")

    token = os.environ.get("DONUT_API_TOKEN")
    if not token:
        with warnings.catch_warnings():
            warnings.simplefilter("error", getpass.GetPassWarning)
            try:
                token = getpass.getpass("Donut API token: ")
            except (getpass.GetPassWarning, EOFError):
                raise ValueError("Use a terminal or set DONUT_API_TOKEN.") from None
    if not token or not token.isascii() or not token.isprintable() or " " in token:
        raise ValueError("Invalid Donut API token.")

    try:
        existing = {settings_key(entry["proxy_settings"]) for entry in request("GET", token)}
    except (json.JSONDecodeError, UnicodeError, KeyError, TypeError, AttributeError):
        raise ValueError("Unexpected proxy list from Donut.") from None
    added = 0
    for proxy in proxies:
        key = settings_key(proxy["proxy_settings"])
        if key in existing:
            continue
        request("POST", token, proxy)
        existing.add(key)
        added += 1
    print(f"Donut proxies: {added} added, {len(proxies) - added} already present.")


if __name__ == "__main__":
    try:
        main()
    except ValueError as error:
        sys.exit(str(error))
    except KeyboardInterrupt:
        sys.exit(130)
