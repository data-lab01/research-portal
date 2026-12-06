# Changelog

All notable changes are listed here. Versions follow [semantic versioning](https://semver.org): an update within
the same major version keeps your `.env`, accounts and files working.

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

* 1.2: an administration web page, usage dashboards (Grafana), disk quotas and automatic `/scratch` clean-up.
* 1.3: software modules (Lmod) and Apptainer containers; Jupyter AI connected to Campus AI; self-registration
  with approval.
* 1.4: course mode (nbgrader assignments, Moodle LTI).
