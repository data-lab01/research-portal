# Research Computing Portal

**A web portal to the university's own computing power.** Students and researchers sign in with a browser and get
JupyterLab, RStudio, VS Code, a terminal and their files, plus a job scheduler that shares one server, or a few,
fairly between everyone. No installing software, no command line needed to start.

Built on [Open OnDemand](https://openondemand.org) (widely used by universities for their research computers)
and the [Slurm](https://slurm.schedmd.com) scheduler, packaged with Docker so a university ICT team can run it on
one ordinary server.

Packaged by **Robert Bakyayita** · MIT License · part of the classroom tool suite
([JupyterHub](https://github.com/data-lab01/classroom-jupyterhub),
[Identity](https://github.com/data-lab01/classroom-identity),
[GitLab](https://github.com/data-lab01/classroom-gitlab),
[RStudio](https://github.com/data-lab01/classroom-rstudio),
[Overleaf](https://github.com/data-lab01/classroom-overleaf),
[Campus AI](https://github.com/data-lab01/campus-ai))

| Sign in | Dashboard |
|---|---|
| ![Sign-in page](docs/images/signin.png) | ![Dashboard](docs/images/dashboard.png) |
| JupyterLab | RStudio |
| ![JupyterLab](docs/images/jupyterlab.png) | ![RStudio](docs/images/rstudio.png) |

## What people get

| | |
|---|---|
| **JupyterLab** | Python 3 and R notebooks with pandas, NumPy, SciPy, scikit-learn, matplotlib, seaborn, statsmodels |
| **RStudio** | RStudio Server for R scripts, R Markdown and Quarto (x86_64 servers) |
| **VS Code** | Visual Studio Code in the browser (code-server), with a terminal |
| **Terminal** | A shell on the compute node in the browser: `sbatch`, `squeue`, `git`, `R`, `python` |
| **Files** | Upload, download, edit and share files; home folders plus shared project folders |
| **Jobs** | Job Composer and Active Jobs for long calculations that run without a browser |
| **Fair sharing** | Limits per person, separate shares for students, staff and research projects; people who used less recently go first |
| **Accounts** | Bulk accounts from a list of student or staff IDs, with printable slips; or the university's single sign-on |

## Quick start

On a Linux server (Ubuntu 22.04/24.04, Debian 12, Rocky/RHEL 9; x86_64 or ARM64) with a DNS name such as
`research.umu.ac.ug`:

```bash
sudo mkdir -p /opt/research-portal
sudo docker run --rm -v /opt/research-portal:/kit wamarobert/research-portal:1.0.0 get-kit
cd /opt/research-portal
sudo bash install.sh
```

The installer checks the server, asks five questions (university name, web address, e-mail domain, help contact,
certificate), writes `.env` with fresh secrets, starts everything and creates a first staff account for you.
Then add people:

```bash
sudo ./manage.sh add-users student students.txt    # one "ID" or "ID, Full Name" per line
sudo ./manage.sh add-users staff staff.txt
sudo ./manage.sh project create genomics2026 --owner gnamuli --title "Cassava genomics"
```

Passwords and printable slips are written to `out/`. People sign in at `https://<your address>` with
`<ID>@<your domain>` and the password on their slip.

**Server size.** 4 CPU cores and 16 GB of memory run a class of about 20 at a time with small notebooks; the
software itself needs about 2 GB. Everything else goes to people's sessions and jobs, shared by the scheduler. See
[docs/ADMIN-GUIDE.md](docs/ADMIN-GUIDE.md#sizing).

## How it fits together

```
 browser ──HTTPS──▶ caddy ─┬─▶ dex          sign-in: account-slip passwords and/or university SSO
                           └─▶ portal       Open OnDemand: dashboard, files, apps, job composer
                                 │  sbatch, squeue (Slurm)       │ proxies notebooks and sessions
                                 ▼                               ▼
                           controller ◀── munge ──▶ node1   runs the jobs: JupyterLab, RStudio,
                           slurmctld, slurmdbd,             VS Code, batch scripts; terminal (SSH)
                           accounts, rp tool ─── db (MariaDB: usage history for fair share)
```

All containers share the home folders (`/home`), project folders (`/projects`) and accounts. The compute node
uses the whole server by default; GPUs are added with one setting.

## Documentation

| For | Read |
|---|---|
| Students | [docs/STUDENT-GUIDE.md](docs/STUDENT-GUIDE.md): signing in, notebooks, files, saving work |
| Lecturers | [docs/LECTURER-GUIDE.md](docs/LECTURER-GUIDE.md): accounts for a class, sharing materials, lab sessions |
| Researchers | [docs/RESEARCHER-GUIDE.md](docs/RESEARCHER-GUIDE.md): batch jobs, projects, GPUs, fair share |
| ICT administrators | [docs/ADMIN-GUIDE.md](docs/ADMIN-GUIDE.md): install, accounts, SSO, limits, GPUs, backups, troubleshooting |
| Branding | [docs/CUSTOMISING.md](docs/CUSTOMISING.md): logo, colours, welcome text, software, apps |
| Maintainers | [docs/MAINTAINING.md](docs/MAINTAINING.md): how the images are built, upgrading Open OnDemand and Slurm |

## Status and limits of version 1.0

* Tested end to end on Docker: sign-in, dashboard, JupyterLab, VS Code, terminal, batch jobs, fair-share limits,
  accounts, projects, backup and restore (ARM64), and RStudio (x86_64). RStudio is offered only when the compute
  node is x86_64 (RStudio Server is not made for ARM on RHEL 9).
* Not yet tested on real hardware: NVIDIA GPUs, and single sign-on against a real identity provider. Both are
  configured the standard way; please report problems.
* One compute node (the same server). Adding more servers is planned (see [CHANGELOG.md](CHANGELOG.md)).
* Inside Docker, Slurm reserves CPUs for each job but cannot pin processes to them; memory limits are enforced by
  stopping jobs that use more than they asked for. Fine for teaching and shared research servers; a cluster of
  dedicated machines should use a bare-metal Slurm installation.

## Licences

This kit is MIT licensed. It installs unmodified open-source software under its own licences: Open OnDemand (MIT),
Slurm (GPL-2.0, built from the official source with one small container patch in `images/patches/`), Dex
(Apache-2.0), JupyterLab (BSD-3), code-server (MIT), RStudio Server (AGPL-3.0), R (GPL-2/3), Caddy (Apache-2.0),
MariaDB (GPL-2.0). The Open OnDemand credit stays in the portal footer.
