# Security Policy

This project is designed for local-first use on trusted devices and trusted local networks.

## Reporting

Please report security issues privately to the repository owner rather than opening a public issue with exploit details.

## Data Handling

- Do not commit real `.env` files, local SQLite databases, backups, user media, passwords, tokens, keystores, or private keys.
- The server is intended for localhost and same-LAN mobile access. Do not expose it directly to the public internet.
- Mobile sessions and user learning state are separate from content library data.

## Supported Scope

Security fixes for the current `main` branch are in scope. Historical generated artifacts and local machine reports are intentionally excluded from the public repository.
