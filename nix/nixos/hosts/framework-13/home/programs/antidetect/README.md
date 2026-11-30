# Antidetect browsers (framework-13)

Thin Home Manager modules that install **Donut Browser** and **AliasMode**.

- Nix owns: install, desktop entries, and the Agenix secret path.
- The browsers own: profiles, cookies, extensions, and proxy attachment.

## Secrets

Run `manage-secret proxies.age` to edit the encrypted list in `nix/secrets/`.
After applying the NixOS configuration, `$PROXIES` points to the decrypted
file at `/run/agenix/proxies`. Donut’s importer reads it at runtime.

Paste this suggested CSV into the editor, one row per proxy endpoint.
In Decodo, `endpoint:port` is an address format, not a protocol. For example,
select `HTTP` and split `isp.decodo.com:10001` into `host` and `port`.
Fill in the credentials from the dashboard. Quote fields containing commas,
and double any quotes inside quoted fields.

`exit_ip`, `location` (two-letter country code), `city`, and `asn` are optional
metadata. Fill them in only after confirming which exit IP goes with each port;
don't assume the dashboard lists them in the same order.

```csv
protocol,host,port,username,password,exit_ip,location,city,asn
http,isp.decodo.com,10001,<username>,<password>,,,,
http,isp.decodo.com,10002,<username>,<password>,,,,
http,isp.decodo.com,10003,<username>,<password>,,,,
```

## Import into Donut

Start Donut with its local API enabled on `127.0.0.1:10108`, then run
`donut-import-proxies` and paste the API token at the hidden prompt.
For scripting, the command also accepts `DONUT_API_TOKEN` from the environment.
New proxies are named `exit_ip - city, location, asn`. If the exit IP is missing,
the name starts with `host:port`; other blank fields are omitted.
The importer skips entries with identical settings and does not update or delete
existing entries. Assign the saved proxies to profiles in Donut.

For a manual single-proxy POST, open a private copy of
[`create.toml`](donut/misc/requests/proxies/create.toml) in Zaku and replace
the example values. Don’t save real credentials in the tracked request.

AliasMode import is still pending.

No Playwright proxy integration or cross-OS fingerprint work in this PR.
