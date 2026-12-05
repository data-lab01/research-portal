# Changelog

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

### Planned

* Extra compute nodes on other servers.
* Disk quotas and a usage report page for administrators.
* A desktop app (Linux desktop in the browser) for GUI software.
