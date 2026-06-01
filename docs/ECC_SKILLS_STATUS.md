# ECC Skills Status

This public repository includes the project hooks used to resolve a shared Codex skills library, but it does not include any real machine identifiers, hostnames, MAC addresses, private paths, or local skill inventories.

For local development:

1. Copy `.codex-skills-link.json` to `.codex-skills-link.local.json` if you need private machine-specific values.
2. Update the local file with your hostname, optional MAC address, and `skills_root`.
3. Keep private overrides out of git.

The template `.codex-skills-link.json` exists so project checks can run in a fresh clone without exposing a contributor's workstation details.
