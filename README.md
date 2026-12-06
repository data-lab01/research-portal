<div align="center">

<img src="docs/images/logo.svg" alt="" width="84">

# Research Computing Portal

**A web portal to the university's own computing power.**<br>
JupyterLab, RStudio, VS Code, a Linux desktop, a terminal and files in the browser, plus a scheduler that shares
the servers fairly between students, staff and research projects.

[![Release](https://img.shields.io/github/v/release/data-lab01/research-portal?label=release&color=1f6feb)](https://github.com/data-lab01/research-portal/releases)
[![Build](https://img.shields.io/github/actions/workflow/status/data-lab01/research-portal/docker-publish.yml?branch=main&label=build%20%26%20tests)](https://github.com/data-lab01/research-portal/actions/workflows/docker-publish.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)
[![Docker pulls](https://img.shields.io/docker/pulls/wamarobert/research-portal?logo=docker&logoColor=white)](https://hub.docker.com/r/wamarobert/research-portal)
[![Image size](https://img.shields.io/docker/image-size/wamarobert/research-portal-node/latest?label=node%20image&logo=docker&logoColor=white)](https://hub.docker.com/r/wamarobert/research-portal-node)
<br>
[![Platforms](https://img.shields.io/badge/platforms-amd64%20%7C%20arm64-informational)](https://hub.docker.com/r/wamarobert/research-portal/tags)
[![Open OnDemand](https://img.shields.io/badge/Open%20OnDemand-4.2.5-0b5394)](https://openondemand.org)
[![Slurm](https://img.shields.io/badge/Slurm-26.05.6-2e7d32)](https://slurm.schedmd.com)
[![Rocky Linux](https://img.shields.io/badge/base-Rocky%20Linux%209-10b981?logo=rockylinux&logoColor=white)](https://rockylinux.org)
[![Docs](https://img.shields.io/badge/docs-guides-8250df)](docs/README.md)

[Try it](#try-it-on-your-laptop) ·
[Quick start](#quick-start) ·
[Features](#what-people-get) ·
[Documentation](#documentation) ·
[Scaling out](#scaling-out) ·
[Changelog](CHANGELOG.md) ·
[Security](SECURITY.md)

</div>

---

Built on [Open OnDemand](https://openondemand.org), the portal many universities use for their research
computers, and the [Slurm](https://slurm.schedmd.com) scheduler. It is packaged with Docker so a university ICT
team can run it on one ordinary server and add more servers later. Nothing to install for students, and no
command line needed to start.

Packaged by **Robert Bakyayita** · MIT License · part of the classroom tool suite
([JupyterHub](https://github.com/data-lab01/classroom-jupyterhub) ·
[Identity](https://github.com/data-lab01/classroom-identity) ·
[GitLab](https://github.com/data-lab01/classroom-gitlab) ·
[RStudio](https://github.com/data-lab01/classroom-rstudio) ·
[Overleaf](https://github.com/data-lab01/classroom-overleaf) ·
[Campus AI](https://github.com/data-lab01/campus-ai))

<p align="center">
  <img src="docs/images/signin.png" alt="The sign-in page" width="100%">
</p>

| Dashboard | JupyterLab |
|:---:|:---:|
| ![Dashboard with apps and each person's limits](docs/images/dashboard.png) | ![JupyterLab with a notebook](docs/images/jupyterlab.png) |
| **VS Code** | **Linux desktop** |
| ![VS Code in the browser](docs/images/vscode.png) | ![Xfce desktop in the browser](docs/images/desktop.png) |
| **Administration page** | **Usage dashboards (Grafana)** |
| ![Administration page](docs/images/admin.png) | ![Grafana usage dashboard](docs/images/grafana.png) |
| **AI assistant in JupyterLab** (Campus AI) | **Programs on demand** (QGIS on the desktop) |
| ![Jupyternaut answering in the JupyterLab chat](docs/images/ai-assistant.png) | ![QGIS started on the Linux desktop](docs/images/qgis.png) |
| **Request an account** | **Files with project, scratch and Google Drive** |
| ![The request-an-account page](docs/images/register.png) | ![Files app with shortcuts and a cloud drive](docs/images/files.png) |
| **Job templates** | **LibreOffice** |
| ![Job Composer templates](docs/images/job-templates.png) | ![LibreOffice on the desktop](docs/images/libreoffice.png) |
| **RStudio** (x86_64) | **Terminal** |
| ![RStudio Server](docs/images/rstudio.png) | ![Terminal with the scheduler](docs/images/terminal.png) |

## What people get

| | |
|---|---|
| **JupyterLab** | Python 3 and R notebooks with pandas, NumPy, SciPy, scikit-learn, matplotlib, seaborn, statsmodels |
| **RStudio** | RStudio Server for R scripts, R Markdown and Quarto (x86_64 servers) |
| **VS Code** | Visual Studio Code in the browser (code-server), with a terminal |
| **Linux desktop** | An Xfce desktop in the browser (noVNC) with LibreOffice, Inkscape and GIMP; QGIS, GNU Octave, ParaView and gnuplot added on demand with their own tiles |
| **Terminal** | A shell on the compute node in the browser: `sbatch`, `squeue`, `git`, `R`, `python` |
| **Files** | Upload, download, edit and share files; home, project folders and scratch in one place, plus each person's own Google Drive or OneDrive |
| **Jobs** | Job Composer with ready-made templates (Python, R, job arrays, containers, GPU, Octave) and Active Jobs |
| **Software modules** | `module load` with Lmod, a Module Browser, and one-command installs into `/software` (catalogue, Spack, or your own MATLAB, Stata, SPSS with their own tiles) |
| **Containers** | Apptainer in sessions and jobs: `apptainer exec docker://...` (optional) |
| **AI assistant** | Jupyter AI chat and `%%ai` in JupyterLab, connected to the university's own Campus AI server (optional) |
| **Account requests** | A "Request an account" page; administrators approve or reject on the Administration page (optional) |
| **Job e-mails** | When a batch job ends, an e-mail with what it used against what it asked for, and advice for next time |
| **Fair sharing** | Limits per person, separate shares for students, staff and research projects; people who used less recently go first |
| **Storage quotas** | Everyone sees their home folder use; warnings at the quota, new jobs paused far above it; `/scratch` cleaned daily |
| **Administration** | A page for the ICT team: servers, CPU use, waiting jobs and why, use per account, job efficiency per person, storage; optional Grafana dashboards for term reports |
| **Accounts** | Bulk accounts from a list of student or staff IDs, with printable slips; or the university's single sign-on |

## Try it on your laptop

With Docker Desktop (Windows, macOS) or Docker Engine (Linux) and 8 GB of memory:

```bash
mkdir research-portal-test && cd research-portal-test
docker run --rm -v "$PWD":/kit wamarobert/research-portal:1.3.0 get-kit
bash install.sh --yes --host localhost --name "Uganda Martyrs University, Nkozi" --domain umu.ac.ug --demo
```

Open **https://localhost** (accept the certificate warning) and sign in with a sample account:

| Account | E-mail | Password |
|---|---|---|
| Staff and administrator | `gnamuli@umu.ac.ug` | `jzj9-eaq4-5b4a` |
| Student | `2024-b021-10123@umu.ac.ug` | `3hfj-7j3g-kmsb` |
| Student | `2024-b021-10124@umu.ac.ug` | `r8p4-695r-8fp8` |
| Student | `2024-b021-10125@umu.ac.ug` | `dhs4-buf8-jf5f` |

These passwords are public, so sample accounts are only created on test addresses (`localhost`, `*.test`,
`*.local`). See [Try it on your own computer](docs/ADMIN-GUIDE.md#try-it-on-your-own-computer).

## Quick start

On a Linux server (Ubuntu 22.04/24.04, Debian 12, Rocky/RHEL 9; x86_64 or ARM64) with a DNS name such as
`research.umu.ac.ug`:

```bash
sudo mkdir -p /opt/research-portal
sudo docker run --rm -v /opt/research-portal:/kit wamarobert/research-portal:1.3.0 get-kit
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

## Scaling out

Start on one server. When it is full, add compute servers, each running only the node image:

```bash
sudo ./manage.sh node add node2 10.10.4.12 --cpus 64 --memory-gb 250 --gpus 2
# copy the folder it prints (nodes/node2) to the new server, then on that server:
sudo docker compose -f docker-compose.node.yml --env-file node.env up -d
```

The scheduler sends sessions and jobs to whichever server has room. All servers share `/home`, `/projects` and the
account files over NFS or a NAS. See [Adding compute servers](docs/ADMIN-GUIDE.md#adding-compute-servers).

## Documentation

| For | Read |
|---|---|
| Students | [docs/STUDENT-GUIDE.md](docs/STUDENT-GUIDE.md): signing in, notebooks, files, saving work |
| Lecturers | [docs/LECTURER-GUIDE.md](docs/LECTURER-GUIDE.md): accounts for a class, sharing materials, lab sessions |
| Researchers | [docs/RESEARCHER-GUIDE.md](docs/RESEARCHER-GUIDE.md): batch jobs, projects, GPUs, fair share |
| ICT administrators | [docs/ADMIN-GUIDE.md](docs/ADMIN-GUIDE.md): install, **[changing settings](docs/ADMIN-GUIDE.md#changing-settings)**, accounts, SSO, limits, quotas, compute servers, backups, troubleshooting |
| Branding | [docs/CUSTOMISING.md](docs/CUSTOMISING.md): logo, colours, welcome text, software, apps |
| Maintainers | [docs/MAINTAINING.md](docs/MAINTAINING.md): how the images are built, upgrading Open OnDemand and Slurm |

## Status

* **Tested end to end on Docker:** sign-in, dashboard, JupyterLab, VS Code, the Linux desktop, terminal, batch
  jobs, job e-mails, fair-share limits, storage quotas, the Administration page, Grafana, accounts, projects, a
  second compute server, backup and restore (ARM64), and RStudio (x86_64). RStudio is offered only when the compute servers are x86_64 (RStudio Server is not made for
  ARM on RHEL 9).
* **Not yet tested on real hardware:** NVIDIA GPUs, and single sign-on against a real identity provider. Both are
  configured the standard way; please [report problems](https://github.com/data-lab01/research-portal/issues).
* Inside Docker, Slurm reserves CPUs for each job but cannot pin processes to them. Memory limits are enforced by
  stopping jobs that use more than they asked for. That is fine for teaching and shared research servers; a cluster
  of dedicated machines should use a bare-metal Slurm installation.

## Licences

This kit is MIT licensed. It installs unmodified open-source software under its own licences: Open OnDemand (MIT),
Slurm (GPL-2.0, built from the official source with one small container patch in `images/patches/`), Dex
(Apache-2.0), JupyterLab (BSD-3), code-server (MIT), Xfce (GPL-2.0), TigerVNC (GPL-2.0), noVNC (MPL-2.0), LibreOffice (MPL-2.0, from libreoffice.org), Inkscape, GIMP (GPL), rclone (MIT); added on demand from conda-forge: QGIS, GNU Octave, gnuplot (GPL), ParaView (BSD-3-Clause), micromamba (BSD-3-Clause); Lmod (MIT), Apptainer (BSD-3-Clause), Jupyter AI (BSD-3-Clause), Spack (Apache-2.0/MIT, downloaded on first use), Grafana (AGPL-3.0, optional), RStudio Server (AGPL-3.0), R (GPL-2/3), Caddy (Apache-2.0),
MariaDB (GPL-2.0). The Open OnDemand credit stays in the portal footer.
