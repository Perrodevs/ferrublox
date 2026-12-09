# Contributing

Explain the affected workflow and include reproducible test steps. Keep Rust domain logic portable and put Apple-specific integrations in the macOS adapter. Prefer small changes with a focused regression test for every reproducible defect.

- Run `./scripts/test` on Apple Silicon for Rust formatting, Clippy, dependency inventory, Rust tests and Swift tests.
- For UI changes, check light and dark themes, reduced motion, keyboard navigation and both Spanish and English. Label fixtures, offscreen renders and real captures accurately.
- Use isolated application data for import/export and integration tests. Use fixtures for Roblox launch and Discord activity unless the maintainer has authorized the real operation.
- Document the source and license before reusing code or assets. Keep test evidence, personal file paths, account material and private logs outside tracked files.

The repository is private and public licensing of the original code is pending the maintainer's decision. [Third-party notices](THIRD_PARTY_NOTICES.md) · [Security reporting](SECURITY.md) · [Architecture](docs/ARCHITECTURE.md)
