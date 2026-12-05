# Contributing

Thank you for helping. Issues and pull requests are welcome: bug reports from real installations, fixes,
documentation, translations of the guides, and new apps.

* **Bugs**: say what you did, what you expected and what happened; include `sudo ./manage.sh status` and the
  relevant `sudo ./manage.sh logs <service>` output. Remove passwords and personal data first.
* **Changes**: keep the kit simple for a small ICT team to run. Every setting belongs in `.env.example` with an
  explanation, every task in `manage.sh`, and every change in the docs and `CHANGELOG.md`.
* **Build and test** (see `docs/MAINTAINING.md`):

  ```bash
  ./sync-kit.sh
  docker build --target test images          # unit tests of the administration tool
  docker build --target server -t research-portal:dev images
  docker build --target node -t research-portal-node:dev images
  ```

  then run the kit with `PORTAL_IMAGE=research-portal NODE_IMAGE=research-portal-node PORTAL_VERSION=dev` in
  `.env` and try the change in a browser.
* By contributing you agree that your contribution is licensed under the MIT License of this project.
