# Changelog

All notable changes are listed here. Versions follow [semantic versioning](https://semver.org): an update within
the same major version keeps your `.env`, accounts and files working.

## 1.2.0 (2026-12)

### Added

* **A new sign-in page.** Split screen with the university's name, a headline and the apps on a brand-coloured
  panel (or a campus photo: `branding/login-background.jpg`), a cleaner form with a show-password button, clear
  single sign-on buttons, and a layout for phones.
* **Administration page** for members of the new `rp-admins` group (`./manage.sh admin add <user>`): compute
  servers, CPU use, running and waiting jobs with the reasons, CPU hours per day, use per account, the top people
  with their **job efficiency**, storage against quotas and the current settings. Refreshed every 10 minutes.
* **Usage dashboards (Grafana)**, optional: `./manage.sh monitoring on` starts Grafana at `/grafana/` with a
  ready-made dashboard read from Slurm's accounting database: CPU hours by account and by app, jobs by outcome,
  waiting times and top people, for any period.
* **Storage quotas**: home and project folders are measured hourly. Everyone sees their use in the "Your account"
  panel; an e-mail warns at the quota; above `QUOTA_BLOCK_PERCENT` new jobs are refused with a clear message.
  Defaults in `.env`, exceptions with `./manage.sh quota set`.
* **`/scratch` clean-up**: files untouched for `SCRATCH_MAX_DAYS` (14) days are deleted daily on every server.
* **Sample accounts** for trying the portal: `install.sh --demo` or `./manage.sh demo`, with the logins printed in
  the README and guide. Only possible on test addresses (`localhost`, `*.test`, `*.local`).
* **"Changing settings"** in the administrator guide: every setting, what it does, its default, and whether it is
  applied with `setup` (sessions and jobs keep running) or `restart`.
* `./manage.sh setup` now applies changed settings from `.env` without touching the compute server.
* `install.sh` runs without root where the user can use Docker (Docker Desktop on Windows and macOS), and reads
  the memory Docker really has.
* New screenshots of every app, the administration page and the dashboards.

### Fixed

* Restarting the controller (`manage.sh restart`, `update`, `node add`, `monitoring on`) could lose queued and
  running jobs: the scheduler was stopped before it saved its job list. It now shuts down cleanly.
* After a restart of the portal, people who had been signed in got "Service Unavailable" until the container was
  recreated (stale per-user process files). They are now cleared at start.
* `manage.sh restart` and `update` say how many sessions and jobs are running on the main server, and ask before
  stopping them.
* The top menu no longer wraps its labels on screens 1400–1800 pixels wide.

### Upgrading from 1.1

Back up, fetch the new kit, set `PORTAL_VERSION=1.2.0` in `.env` and copy the new blocks ("Storage quotas",
"Usage dashboards", `SCRATCH_MAX_DAYS`) from `.env.example`. Then `sudo ./manage.sh update` and make yourself an
administrator: `sudo ./manage.sh admin add <your username>`. Quotas then only warn: check `./manage.sh quota`
after the first hourly measurement, adjust the quotas, and only then add `QUOTA_BLOCK_PERCENT=110` to refuse new
jobs above them (new installs have it from the start).

## 1.1.0 (2026-12)

### Added

* **Linux desktop app.** An Xfce desktop in the browser (TigerVNC + noVNC) for programs with windows, with a file
  manager, terminal, text editor and Firefox. Pop-ups that make no sense on a shared server (screen lock, power
  manager, PolicyKit) are switched off.
* **Job e-mails with efficiency advice.** When a batch job ends, fails or reaches its time limit, its owner gets an
  e-mail. It shows the run time, CPU cores and memory reserved against those actually used, and gives plain advice
  such as "ask for 2 cores next time" or "--mem=24G". Uses the university's SMTP server (`SMTP_*` in `.env`).
  On for batch jobs by default, never for portal sessions. People opt out with `~/.no-job-emails`, or
  administrators with `JOB_EMAILS=off`. `./manage.sh mail-test <address>` checks the settings.
* **More compute servers.** `./manage.sh node add node2 <address> --cpus N --memory-gb N [--gpus N]` adds a server
  to the scheduler and makes a set-up folder for it (compose file, settings, scheduler key). The new server joins
  with one command using Slurm's "configless" mode, so there is no configuration to copy. Also `node list`, `node kit`
  and `node remove`, and `node resume <name>`.
* **Shared storage settings** `HOME_PATH`, `PROJECTS_PATH` and `ACCOUNTS_PATH` for NFS or a NAS, and
  `SLURM_BIND` to open the scheduler port to compute servers.
* Badges, a project logo and screenshots of every app in the README; issue and pull-request templates.

### Fixed

* RStudio (x86_64) started and signed in only with RStudio versions before 2026: the portal now creates R's
  documentation folder, sends RStudio's sign-in token, keeps RStudio's socket paths short and no longer sets
  `--www-root-path`. Also published as fixed 1.0.0 images.
* The portal offers RStudio according to the compute servers' processor, not the portal's.

### Upgrading from 1.0

Back up, fetch the new kit, set `PORTAL_VERSION=1.1.0` in `.env`, copy the new settings blocks ("Job e-mails" and
"More compute servers") from `.env.example` into `.env`, then `sudo ./manage.sh update`. Nothing else changes.

## 1.0.0 (2026-12)

First release.

* Open OnDemand 4.2.5 portal: dashboard, file manager, terminal, Job Composer, Active Jobs.
* Interactive apps: JupyterLab (Python 3 and R kernels), VS Code (code-server 4.146), RStudio Server 2026.11
  (x86_64), with forms that show each person's limits.
* Slurm 26.05.6 scheduler built from source: `interactive` and `batch` partitions, accounting in MariaDB,
  fair share between students, staff and research projects, per-person limits on CPUs, memory, GPUs and jobs.
* Sign-in through Dex: account-slip passwords and/or the university's OpenID Connect single sign-on; only
  addresses in the university's domain with an account are let in.
* `manage.sh`: bulk accounts from ID lists with printable slips, password resets, projects with shared folders,
  limits and usage reports, backup and restore, updates.
* `install.sh` with unattended mode; `get-kit` delivers the kit from the image.
* Branded sign-in page, dashboard, welcome text; your logo and colour from `branding/` and `.env`.
* GPU support (NVIDIA Container Toolkit, Slurm GRES) through `docker-compose.gpu.yml`.

Known limits: one compute node (the same server); CPU cores are reserved but not pinned inside Docker; GPUs and
single sign-on not yet tested on real hardware/identity providers.

## Planned

* 1.3: software modules (Lmod) and Apptainer containers; Jupyter AI connected to Campus AI; self-registration
  with approval.
* 1.4: course mode (nbgrader assignments, Moodle LTI).
