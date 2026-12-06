# Administrator guide

For the ICT team that installs and runs the Research Computing Portal. Every command runs on the server, in the
install folder (`/opt/research-portal` unless you chose another), as root.

* [Before you start](#before-you-start) · [Sizing](#sizing) · [Install](#install) ·
  [Try it on your own computer](#try-it-on-your-own-computer)
* **[Changing settings](#changing-settings)** · [Accounts](#accounts) · [Administrators](#administrators) ·
  [Projects](#projects) · [Single sign-on](#single-sign-on)
* [Fair sharing and limits](#fair-sharing-and-limits) · [Job e-mails](#job-e-mails) · [GPUs](#gpus) ·
  [Storage](#storage) · [Storage quotas](#storage-quotas) · [Adding compute servers](#adding-compute-servers)
* [Software (modules)](#software-modules) · [Containers](#containers-apptainer) ·
  [AI assistant in JupyterLab](#ai-assistant-in-jupyterlab-campus-ai) · [Cloud drives](#cloud-drives-google-drive-onedrive) · [Account requests](#account-requests)
* [The Administration page](#the-administration-page) · [Usage dashboards](#usage-dashboards-grafana) ·
  [Printing](#printing) · [Backups](#backups) · [Updates](#updates) · [Monitoring](#monitoring) · [Troubleshooting](#troubleshooting)
* [Security notes](#security-notes) · [Command reference](#command-reference)

## Before you start

You need:

* A Linux server: Ubuntu 22.04/24.04, Debian 12 or Rocky/RHEL 9, x86_64 or ARM64. A virtual machine is fine.
  RStudio is only available on x86_64.
* Docker Engine with the Compose plugin (the installer offers to install Docker).
* A DNS name for the server, e.g. `research.umu.ac.ug`, and ports 80 and 443 open from the campus network.
* For a trusted certificate from Let's Encrypt: the server must also be reachable from the internet on ports
  80 and 443. Otherwise use the internal certificate (`CADDY_TLS=internal`) and give people the root certificate
  (see [Certificates](#certificates)), or put the university's own certificate in front.

## Sizing

The software needs about 2 GB of memory and 1 CPU core. Everything else is shared out to people's sessions and
jobs by the scheduler.

| Use | CPU cores | Memory | Disk |
|---|---|---|---|
| A class of 20 with small notebooks (1 core, 2 GB each, not all at once) | 8 | 32 GB | 100 GB + home folders |
| A department: a few classes and a dozen researchers | 32 | 128 GB | 500 GB+ |
| Deep learning | add 1 to 4 NVIDIA GPUs | 64 GB+ | fast SSD for `/scratch` |

The size of the compute node is taken from the server automatically (all CPUs; memory minus
`RESERVED_MEMORY_MB`). Set `NODE_CPUS` and `NODE_MEMORY_MB` in `.env` to give jobs less.

## Install

```bash
sudo mkdir -p /opt/research-portal
sudo docker run --rm -v /opt/research-portal:/kit wamarobert/research-portal:1.3.0 get-kit
cd /opt/research-portal
sudo bash install.sh
```

Unattended (for scripts and configuration management):

```bash
sudo bash install.sh --yes --name "Uganda Martyrs University, Nkozi" --host research.umu.ac.ug \
     --domain umu.ac.ug --contact "the ICT help desk, ict@umu.ac.ug" --admin gnamuli
```

The installer writes `.env` (readable by root only) with fresh secrets, starts the services, waits for the
scheduler and creates a first staff account for you, which is also an [administrator](#administrators).

Every setting is explained in `.env`; see [Changing settings](#changing-settings).

### What runs

| Container | Does |
|---|---|
| `caddy` | HTTPS for the whole site |
| `portal` | Open OnDemand: the dashboard, file manager, apps and job composer |
| `dex` | Sign-in: passwords from account slips and/or the university's single sign-on |
| `controller` | Slurm scheduler and accounting, the account files, the `rp` administration tool |
| `db` | MariaDB with the usage history that fair sharing is calculated from |
| `node1` | The compute node: runs every session and job; has the software (Python, R, VS Code, RStudio) |

Data lives in Docker volumes: `research-portal_home` (home folders), `research-portal_projects`,
`research-portal_accounts`, `research-portal_db` and a few small ones. `docker volume ls` shows them.

## Try it on your own computer

A laptop or desktop with Docker (Docker Desktop on Windows or macOS, Docker Engine on Linux) and 8 GB of memory
runs the whole portal for testing:

```bash
mkdir research-portal-test && cd research-portal-test
docker run --rm -v "$PWD":/kit wamarobert/research-portal:1.3.0 get-kit
bash install.sh --yes --host localhost --name "Uganda Martyrs University, Nkozi" --domain umu.ac.ug --demo
```

(On Linux, put `sudo` in front of the commands.) Open **https://localhost**. The browser warns about the
certificate the first time: choose *Advanced → Proceed*. Then sign in with one of the **sample accounts** that
`--demo` creates:

| Account | Sign-in e-mail | Password | Can do |
|---|---|---|---|
| Staff, administrator | `gnamuli@umu.ac.ug` | `jzj9-eaq4-5b4a` | everything, plus the Administration page |
| Student | `2024-b021-10123@umu.ac.ug` | `3hfj-7j3g-kmsb` | sessions and jobs within the student limits |
| Student | `2024-b021-10124@umu.ac.ug` | `r8p4-695r-8fp8` | the same |
| Student | `2024-b021-10125@umu.ac.ug` | `dhs4-buf8-jf5f` | the same |

The addresses end in your `--domain` (`umu.ac.ug` in the example). On an existing test install, create them with
`./manage.sh demo`.

> **These passwords are public** (they are in this guide), so the portal makes sample accounts only when its
> address is a test address (`localhost`, `*.test`, `*.local`). If you ever forced them onto a real server, run
> `./manage.sh demo remove`. `./manage.sh status` and the Administration page warn while sample accounts exist.

Things to try: start JupyterLab, VS Code or the Desktop; open a terminal and run `squeue --me`; submit a job with
the Job Composer; sign in as the staff account and open **Administration** in the "Your account" panel. RStudio
appears only on x86_64 computers (not on Apple Silicon Macs). To remove the test install:
`./manage.sh uninstall --purge`.

## Changing settings

All settings live in one file, **`.env`**, in the install folder. It was written by the installer and every line
in it is explained. To change a setting:

```bash
cd /opt/research-portal
sudo nano .env                 # or vi; change the value after the "="
sudo ./manage.sh setup         # applies most settings; sessions and jobs keep running
sudo ./manage.sh status        # check that everything is running
```

Rules for the file: one `NAME=value` per line, no spaces around `=`, values with spaces in double quotes
(`INSTITUTION_NAME="Uganda Martyrs University, Nkozi"`), `#` starts a comment. Keep it private: it holds the
secrets (`chmod 600 .env`). `./manage.sh backup` saves `.env` with everything else.

**`setup` or `restart`?** The last column of the table below says which one a setting needs.

* **`./manage.sh setup`** recreates only the scheduler and the portal. Running sessions and jobs continue, and
  people at most see the dashboard reload. Use it for names, colours, contacts, sign-in, limits, time limits,
  shares, quotas and e-mail.
* **`./manage.sh restart`** also restarts the compute server (node1) and the HTTPS front door. It takes about a
  minute and **stops the sessions and jobs running on the main server** (queued jobs, and jobs on extra compute
  servers, are kept). It tells you how many are running and asks first. Needed for the compute server's size,
  `/scratch`, HTTPS and ports, shared storage paths and image versions. Do it when the computer is quiet.

### All settings

| Setting | What it does | Default | Notes | Apply with |
|---|---|---|---|---|
| **Your university** | | | | |
| `INSTITUTION_NAME` | Name on the portal, the sign-in page, slips and e-mails | – | | `setup` |
| `PORTAL_HOST` | The web address people type | – | Changing it: update DNS and the SSO redirect URI too | `restart` |
| `ACCOUNT_EMAIL_DOMAIN` | Sign-in addresses are `<ID>@<domain>`; other domains are refused | – | Existing accounts keep their address | `setup` |
| `SUPPORT_CONTACT` | Who to contact, shown on the sign-in page, dashboard and e-mails | – | | `setup` |
| `BRAND_COLOUR` | Header and button colour (`#rrggbb`) | `#1d4f91` | Logo and photo: see [CUSTOMISING.md](CUSTOMISING.md) | `setup` |
| **HTTPS** | | | | |
| `CADDY_TLS` | `internal` (own certificate) or an e-mail address (Let's Encrypt) | `internal` | See [Certificates](#certificates) | `restart` |
| `HTTP_PORT`, `HTTPS_PORT` | Ports on the server | `80`, `443` | | `restart` |
| **Sign-in** | | | | |
| `LOCAL_PASSWORDS` | Passwords from account slips | `true` | `false` with SSO only | `setup` |
| `SSO_ISSUER`, `SSO_CLIENT_ID`, `SSO_CLIENT_SECRET`, `SSO_NAME` | The university's single sign-on | empty | See [Single sign-on](#single-sign-on) | `setup` |
| **The compute server** | | | | |
| `NODE_CPUS`, `NODE_MEMORY_MB` | What node1 offers to jobs | whole server | `RESERVED_MEMORY_MB` is kept back for the system | `restart` |
| `NODE_GPUS` | NVIDIA GPUs for jobs | `0` | See [GPUs](#gpus) | `restart` |
| `NODE_SHM_SIZE` | Shared memory for sessions (PyTorch data loaders need more) | `2gb` | | `restart` |
| `SCRATCH_DIR` | A fast disk for `/scratch` | Docker volume | | `restart` |
| `SCRATCH_MAX_DAYS` | Files in `/scratch` untouched this long are deleted daily | `14` | `0` = never | `restart` |
| **Limits per person** | | | | |
| `STUDENT_MAX_CPUS`, `STUDENT_MAX_MEMORY_GB`, `STUDENT_MAX_GPUS`, `STUDENT_MAX_JOBS` | What one student may use at a time | 4, 16, 1, 4 | Applied by `restart` (or `./manage.sh setup` without a restart) | `setup` |
| `STAFF_MAX_CPUS`, `STAFF_MAX_MEMORY_GB`, `STAFF_MAX_GPUS`, `STAFF_MAX_JOBS` | The same for staff | 16, 64, 1, 20 | | `setup` |
| `INTERACTIVE_MAX_HOURS` | Longest JupyterLab/RStudio/VS Code/Desktop session | `8` | | `setup` |
| `BATCH_MAX_DAYS` | Longest batch job | `3` | | `setup` |
| `STUDENT_SHARES`, `STAFF_SHARES`, `RESEARCH_SHARES` | How a busy computer is divided between the groups | 40, 30, 30 | Per project: `./manage.sh project shares` | `setup` |
| **Storage quotas** | | | | |
| `HOME_QUOTA_GB_STUDENT`, `HOME_QUOTA_GB_STAFF` | Home folder quota | 20, 100 | `0` = none. One person: `./manage.sh quota set` | `setup` |
| `PROJECT_QUOTA_GB` | Project folder quota | `500` | | `setup` |
| `QUOTA_BLOCK_PERCENT` | Above this % of the quota, new jobs are refused | `110` | `0` (or missing, after an upgrade) = only warn | `setup` |
| **Usage dashboards** | | | | |
| `GRAFANA`, `COMPOSE_PROFILES`, `GRAFANA_ADMIN_PASSWORD` | Grafana at `/grafana/` | off | Use `./manage.sh monitoring on/off` rather than editing | `monitoring on/off` |
| **Software, containers, AI, account requests** | | | | |
| `SOFTWARE_PATH` | A shared folder for `/software` (NFS) | Docker volume | Needed with more compute servers | `restart` |
| `APPTAINER` | Apptainer containers in jobs and sessions | `off` | Use `./manage.sh containers on/off`; read [Containers](#containers-apptainer) | `containers on/off` |
| `CAMPUS_AI_URL`, `CAMPUS_AI_KEY`, `CAMPUS_AI_MODEL` | Jupyter AI connected to Campus AI | empty (off) | See [AI assistant](#ai-assistant-in-jupyterlab-campus-ai); new sessions use it | `setup` |
| `SELF_REGISTRATION`, `SELF_REGISTRATION_ROLES` | The "Request an account" page | `off`, `student,staff` | See [Account requests](#account-requests) | `setup` |
| **Job e-mails** | | | | |
| `SMTP_HOST`, `SMTP_PORT`, `SMTP_SECURITY`, `SMTP_USER`, `SMTP_PASSWORD`, `SMTP_FROM` | The university's mail server | none | Test: `./manage.sh mail-test <address>` | `setup` |
| `JOB_EMAILS` | `batch` (e-mails for batch jobs) or `off` (only when a job asks) | `batch` | | `setup` |
| **More compute servers** | | | | |
| `SLURM_BIND`, `CONTROLLER_ADDRESS` | Let extra compute servers reach the scheduler | `127.0.0.1` | See [Adding compute servers](#adding-compute-servers) | `restart` |
| `HOME_PATH`, `PROJECTS_PATH`, `ACCOUNTS_PATH` | Folders on shared storage instead of Docker volumes | volumes | Move data first, see [Storage](#storage) | `restart` |
| **Images** | | | | |
| `PORTAL_VERSION` | Version of the portal images | current release | Change it only when updating, see [Updates](#updates) | `restart` |
| `PORTAL_IMAGE`, `NODE_IMAGE` | Your own images, e.g. a node with extra software | official images | See [CUSTOMISING.md](CUSTOMISING.md) | `restart` |
| **Secrets** (made by the installer) | | | | |
| `DB_PASSWORD` | Password of the accounting database | random | **Do not change** after installing: the database keeps the old one | – |
| `OIDC_CLIENT_SECRET`, `OIDC_CRYPTO_PASSPHRASE` | Between the portal and the sign-in service | random | Changing them signs everyone out; harmless otherwise | `setup` |

### Settings for one person, project or server

Some things are not in `.env` because they differ per person; `manage.sh` changes them at once, without a
restart:

| To change | Command |
|---|---|
| Who is an administrator | `./manage.sh admin add gnamuli` / `admin remove …` |
| A person's or project's storage quota | `./manage.sh quota set u2024-b021-10123 40` (GB; `0` = none) |
| A project's share of the computer, or its members | `./manage.sh project shares genomics2026 20`, `project add …` |
| A password | `./manage.sh reset-password <username>` |
| Compute servers | `./manage.sh node add|remove …` |
| Usage dashboards | `./manage.sh monitoring on|off` |

### Things that are files, not settings

* **Logo, sign-in photo and welcome text**: put `logo.png`, `login-background.jpg` and `welcome.md` in `branding/`,
  then `./manage.sh setup` ([CUSTOMISING.md](CUSTOMISING.md)).
* **Software on the compute servers**: your own node image built on the official one ([CUSTOMISING.md](CUSTOMISING.md)).
* **Anything else in the containers** (an extra app, a mounted dataset): a `docker-compose.override.yml` next to
  `docker-compose.yml`; Docker Compose reads it automatically and updates never overwrite it.

Files inside the containers (Slurm's `slurm.conf`, Open OnDemand's configuration) are regenerated from `.env` at
every start: edits there are lost. If something you need is not a setting,
[open an issue](https://github.com/data-lab01/research-portal/issues).

## Accounts

Every person needs an account on the portal, also when the university's single sign-on is used (SSO only replaces
the password). Accounts are made from lists of IDs:

```text
# students.txt: one ID per line, optionally followed by a comma and the full name
2024-B021-10123, Achieng Sarah
2024-B021-10124, Okello Brian
2024-B021-10125
```

```bash
sudo ./manage.sh add-users student students.txt
sudo ./manage.sh add-users staff staff.txt
sudo ./manage.sh add-user staff gnamuli "Dr Grace Namuli"
```

* People sign in as `<ID>@<ACCOUNT_EMAIL_DOMAIN>` (e.g. `2024-B021-10123@umu.ac.ug`), case does not matter.
* The Linux username is the ID in lowercase, with a `u` in front if it starts with a digit
  (`u2024-b021-10123`). It shows in the terminal, in job lists and in file ownership.
* Each run writes `out/accounts-<role>-<date>.csv` and a printable `.html` page of slips (one per person, with
  the address, sign-in e-mail and password). **The files are private: hand out the slips, then delete them.**
  `manage.sh status` reminds you while any are left.
* Passwords look like `kq7m-xh3p-t9fd`: easy to type from a slip. People cannot change their own password; the
  ICT team gives new ones with `reset-password`.
* Lists can be run again: existing accounts are skipped.

| Task | Command |
|---|---|
| New password(s) | `sudo ./manage.sh reset-password u2024-b021-10123` |
| See all accounts | `sudo ./manage.sh list-users` or `list-users --role student` |
| Remove accounts (end of course) | `sudo ./manage.sh remove-user u2024-b021-10123 u2024-b021-10124` |
| …and delete their files too | add `--delete-files` (otherwise the home folder is kept) |

**Students and staff** differ only in their limits (see below) and Slurm account. Lecturers and researchers are
`staff`.

## Administrators

Administrators see an **Administration** button in the "Your account" panel of the dashboard. It opens a page
with the compute servers, CPU use, waiting jobs and why they wait, use per account and person with job
efficiency, storage against quotas and the current settings (see [The Administration page](#the-administration-page)).
The installer makes your first account an administrator. Others must be staff accounts:

```bash
sudo ./manage.sh admin add gnamuli okello     # usernames, as list-users shows them
sudo ./manage.sh admin remove okello
sudo ./manage.sh admin list
```

Being an administrator of the portal gives no extra rights on the server or in jobs: changes are still made with
`manage.sh` on the server.

## Projects

A project is a research group or a course team: a shared folder `/projects/<name>` that only members can read and
write, and a Slurm account with its own fair share.

```bash
sudo ./manage.sh project create genomics2026 --owner gnamuli --title "Cassava genomics" --shares 20
sudo ./manage.sh project add genomics2026 u2024-b021-10123 jkato
sudo ./manage.sh project remove genomics2026 jkato
sudo ./manage.sh project shares genomics2026 40
sudo ./manage.sh project list
sudo ./manage.sh project delete genomics2026        # the folder is kept until you remove it by hand
```

Members see the new folder in their next session. Jobs run under the person's default account (students or staff);
to charge a project, researchers add `#SBATCH --account=genomics2026` (see the researcher guide).

## Single sign-on

People can sign in with their usual university account (Keycloak, Microsoft Entra ID, Google Workspace, Shibboleth
through an OIDC bridge, or the classroom-identity kit). The portal uses OpenID Connect through Dex.

1. In your identity provider, register a client (application):
   * Client ID: e.g. `research-portal`; confidential client with a secret
   * Redirect URI: `https://<PORTAL_HOST>/dex/callback`
   * Scopes: `openid profile email`; the e-mail address must be in the token
2. In `.env`:

   ```ini
   SSO_ISSUER=https://login.umu.ac.ug/realms/umu      # the issuer URL (…/.well-known/openid-configuration works)
   SSO_CLIENT_ID=research-portal
   SSO_CLIENT_SECRET=<the secret>
   SSO_NAME="UMU account"
   LOCAL_PASSWORDS=true      # false = SSO only (slips then contain no password)
   ```

3. `sudo ./manage.sh restart`

The e-mail address the identity provider sends must be `<ID>@<ACCOUNT_EMAIL_DOMAIN>` for an existing account;
anyone else sees a polite "no account yet" page. With Microsoft Entra ID, the address is often the user principal
name; check that it matches the IDs you use with `add-users`.

With both SSO and local passwords on, the sign-in page offers both. Keep `LOCAL_PASSWORDS=true` at least until
SSO works, so you are not locked out.

## Fair sharing and limits

Three things keep one server fair:

1. **Limits per person at any one time** (`.env`, applied with `sudo ./manage.sh restart`):

   ```ini
   STUDENT_MAX_CPUS=4        STAFF_MAX_CPUS=16
   STUDENT_MAX_MEMORY_GB=16  STAFF_MAX_MEMORY_GB=64
   STUDENT_MAX_GPUS=1        STAFF_MAX_GPUS=1
   STUDENT_MAX_JOBS=4        STAFF_MAX_JOBS=20
   ```

   A request above the limit waits until the person's other jobs finish.

2. **Time limits**: `INTERACTIVE_MAX_HOURS` (notebooks, RStudio, VS Code; default 8) and `BATCH_MAX_DAYS` (Job
   Composer and `sbatch`; default 3).

3. **Fair share** when the server is busy: waiting jobs are ordered by how much each group and person used
   recently (usage halves every 7 days). `STUDENT_SHARES`, `STAFF_SHARES` and `RESEARCH_SHARES` split the
   computer between the three groups; each project has its own share inside research.

`sudo ./manage.sh limits` shows the limits and the current fair-share numbers; `sudo ./manage.sh usage 30` shows
CPU hours per account and person, useful for reports to the faculty.

Inside Docker the scheduler reserves CPUs for each job but cannot pin processes to them, so a program that starts
more threads than it asked for can slow its neighbours. Memory is enforced: a job that uses more than it asked
for is stopped (checked every 30 seconds).

## GPUs

1. Install the NVIDIA driver and the [NVIDIA Container Toolkit](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/latest/install-guide.html),
   then check: `sudo docker run --rm --gpus all ubuntu nvidia-smi`
2. In `.env`: `NODE_GPUS=2` (the number of GPUs) and add the line
   `COMPOSE_FILE=docker-compose.yml:docker-compose.gpu.yml`. The installer does both when it finds GPUs.
3. `sudo ./manage.sh restart`

The session forms then offer a GPU choice, and batch jobs ask with `#SBATCH --gres=gpu:1`. `STUDENT_MAX_GPUS` and
`STAFF_MAX_GPUS` cap GPUs per person. Python packages with GPU support (PyTorch, TensorFlow) are installed by
researchers in their own environments (see the researcher guide) or added to the node image (see
[CUSTOMISING.md](CUSTOMISING.md)). GPU support is configured the standard Slurm way but has not yet been tested on
real GPUs.

## Job e-mails

When a batch job ends, fails or reaches its time limit, its owner gets an e-mail like this:

```text
Subject: Job 1042 (cassava-gwas) finished after 2:14:09

Your job 1042 (cassava-gwas) finished.

  State:      COMPLETED (exit code 0:0)
  Run time:   2:14:09 of 1-12:00:00
  CPU cores:  16 reserved, 3.8 used on average
  Memory:     64.0 GB reserved, 9.2 GB used at most
  Account:    genomics2026
  Partition:  batch

Advice for next time:
  * You asked for 16 CPU cores but the job used about 3.8 on average (24%). Ask for 5 next time
    (--cpus-per-task=5), or make sure the program uses the cores (e.g. a threads option set to
    $SLURM_CPUS_PER_TASK). Smaller requests start sooner and leave room for others.
  * You asked for 64.0 GB of memory and the job used at most 9.2 GB. --mem=12G would be enough.
  * The job finished in 2:14:09 of the 1-12:00:00 it asked for. A shorter --time helps it start sooner
    when the computer is busy.
```

This is the most effective way to teach fair use: people see what they wasted, and the computer gets less crowded.

**Set up.** In `.env`, give the university's mail server, then `sudo ./manage.sh restart` and send a test:

```bash
SMTP_HOST=smtp.office365.com      # or smtp.gmail.com, or the campus relay
SMTP_PORT=587
SMTP_SECURITY=starttls            # ssl for port 465; none for a relay inside the campus network
SMTP_USER=research-computing@umu.ac.ug
SMTP_PASSWORD=...                 # an app password if the account uses two-factor sign-in
SMTP_FROM=Research Computing <research-computing@umu.ac.ug>
```

```bash
sudo ./manage.sh mail-test you@umu.ac.ug
```

E-mails go to the address people sign in with. A job can send them elsewhere with `#SBATCH --mail-user=...`, or
ask for more with `#SBATCH --mail-type=BEGIN,END,FAIL`. Portal sessions (JupyterLab, RStudio …) never send e-mails.
People who don't want them create an empty `~/.no-job-emails` file. `JOB_EMAILS=off` in `.env` sends e-mails
only for jobs that ask with `--mail-type`. What was sent, or why not, is logged in the controller's
`/var/log/slurm/mail.log` (`sudo docker compose exec controller tail /var/log/slurm/mail.log`).

## Storage

| Path in sessions | Where | Backed up |
|---|---|---|
| `/home/<user>` | volume `research-portal_home` | yes |
| `/projects/<name>` | volume `research-portal_projects` | yes |
| `/scratch` | volume `research-portal_scratch`, or a fast disk: `SCRATCH_DIR=/data/scratch` in `.env` | no |

To keep home folders, project folders and accounts on a separate disk, an NFS share or a NAS, set `HOME_PATH`,
`PROJECTS_PATH` and `ACCOUNTS_PATH` in `.env` to folders there. To move existing data, stop the portal
(`sudo ./manage.sh stop`), copy it from the volumes (`docker volume inspect research-portal_home` shows where they
are) with `sudo rsync -aHAX`, set the paths and start again. Keep owners and permissions: the files belong to the
portal's account numbers (20100 and up), not to accounts on the host. There are no disk quotas yet;
`sudo du -sh <home folder>/* | sort -h | tail` finds the biggest users.

## Storage quotas

Home and project folders are measured every hour. Each person sees their use in the "Your account" panel
(green, then amber above 80 %, red above the quota); administrators see the biggest folders on the
Administration page; `./manage.sh quota` lists them.

* At **100 %** of the quota the person gets one e-mail (when job e-mails are set up) asking them to make room.
* Above **`QUOTA_BLOCK_PERCENT`** (110 % by default) new jobs and sessions are refused with a message that says
  why; running ones continue. The Files app and the terminal keep working, so people can clean up. The block
  lifts at the next hourly measurement, or at once with `./manage.sh quota measure`.

Defaults come from `.env` (`HOME_QUOTA_GB_STUDENT=20`, `HOME_QUOTA_GB_STAFF=100`, `PROJECT_QUOTA_GB=500`).
Exceptions: `./manage.sh quota set <username or project> <GB>` (`0` = no quota). These quotas are measured, not
enforced by the file system: a running job can still go past the quota until the next measurement. Size the disk
with some room above the sum of quotas.

`/scratch` has no quota but is cleaned daily: files untouched for `SCRATCH_MAX_DAYS` days (14) are deleted on every
compute server. Tell people that `/scratch` is temporary.

## Adding compute servers

One server runs everything to start with (`node1`). When people wait too long, add compute servers: each runs only
the node image, and the scheduler sends sessions and jobs to whichever server has room. You need:

* **Shared storage.** `/home`, `/projects` and the account files must be the same on every server. Use an NFS
  share or a NAS, mounted at the same place on the main server and on every compute server, and set
  `HOME_PATH`, `PROJECTS_PATH` and `ACCOUNTS_PATH` in the main server's `.env` (see [Storage](#storage)). Mount
  it with the `hard` option and keep root squashing off for those folders (the portal creates home folders as
  root).
* **Network.** Compute servers connect to the main server's scheduler on TCP port **6817**. The main server and the
  portal connect to compute servers on port **6818** (Slurm) and to the ports of people's sessions (**1024–65535**).
  Allow only these servers to each other in the firewalls, preferably on a private network.
* **The same processor type** as the main server is simplest; mixing x86_64 and ARM works, but RStudio is then
  hidden.

Steps:

1. On the main server, in `.env`: `SLURM_BIND=0.0.0.0` (or the main server's private address) and
   `CONTROLLER_ADDRESS=<main server's private address>`. Then `sudo ./manage.sh restart`.
2. Add the server, with what it should offer to jobs. Leave a few GB of memory and a core for the system:

   ```bash
   sudo ./manage.sh node add node2 10.10.4.12 --cpus 62 --memory-gb 240 --gpus 2
   ```

   This registers `node2`, restarts the scheduler (queued and running jobs are kept) and creates `nodes/node2/`.
3. Copy that folder to the new server. It holds the scheduler's shared key, so copy it securely and delete it here
   afterwards:

   ```bash
   sudo scp -r nodes/node2 admin@10.10.4.12:~/
   sudo rm -r nodes/node2
   ```

4. On the new server (Docker installed, shared storage mounted):

   ```bash
   cd ~/node2
   sudo docker compose -f docker-compose.node.yml --env-file node.env up -d
   # with NVIDIA GPUs:
   sudo docker compose -f docker-compose.node.yml -f docker-compose.node-gpu.yml --env-file node.env up -d
   ```

5. Back on the main server, `sudo ./manage.sh node list` shows `node2` as `idle` within a minute.

Updates: on each compute server set the new `PORTAL_VERSION` in `node.env` and run the same `up -d` command with
`pull` first (`sudo docker compose -f docker-compose.node.yml --env-file node.env pull`). To retire a server:
`sudo ./manage.sh node remove node2`, then stop it there with `down`.

## Software (modules)

People choose software with **modules**, as on most university clusters:

```bash
module avail                 # what is installed
module load python/3.12      # use it (in a terminal, a batch script, or a notebook's terminal)
module list                  # what is loaded
```

Two modules are built in: `python/3.12` (the JupyterLab environment with the data science packages) and `R`.
Software for everyone goes in **`/software`** on the compute servers: a Docker volume, or `SOFTWARE_PATH` on shared
storage when there is more than one compute server. Each package gets a folder and a module file in
`/software/modulefiles`. `sudo ./manage.sh software` lists what people see.

**With Spack (recommended).** [Spack](https://spack.io) builds thousands of research packages from source with
their dependencies and makes the module file. The first use downloads Spack into `/software/spack`:

```bash
sudo ./manage.sh software spack list bwa            # is there a package?
sudo ./manage.sh software spack info samtools       # versions and options
sudo ./manage.sh software spack install samtools    # build and install (minutes to hours), then the module
sudo ./manage.sh software spack find                # what is installed
sudo ./manage.sh software spack uninstall samtools
```

People then run `module load samtools`. Builds run on node1 and use its CPUs: install big packages outside
teaching hours. Build files go to `/scratch/.spack-stage`.

**By hand.** For software that comes as a ready-made folder (a vendor's Linux build, a Conda environment):

```bash
sudo ./manage.sh software shell                    # a root shell on node1 in /software
mkdir -p /software/qgis-tools/2.1 && cd /software/qgis-tools/2.1 && tar xzf /scratch/qgis-tools-2.1.tar.gz
mkdir -p /software/modulefiles/qgis-tools
cat > /software/modulefiles/qgis-tools/2.1.lua <<'EOF'
help([[QGIS processing tools 2.1 -- ask the GIS lab for help]])
whatis("QGIS processing tools 2.1")
prepend_path("PATH", "/software/qgis-tools/2.1/bin")
prepend_path("LD_LIBRARY_PATH", "/software/qgis-tools/2.1/lib")
EOF
exit
```

People cannot write to `/software`; they install Python and R packages for themselves as before (`pip install
--user`, `install.packages()`). For a lab's own software, a project folder (`/projects/<name>`) works too: members
add their own module folder with `module use /projects/<name>/modulefiles`.


### Ready-made programs (one command)

Big programs are not in the compute-server image, so it stays small. Add them when someone needs them:

```bash
./manage.sh software catalogue        # what can be added, and what is installed
./manage.sh software add qgis         # also: octave, paraview, gnuplot  (optional: a version, e.g. add qgis 4.4.0)
./manage.sh software remove qgis
```

Each is installed once from conda-forge into `/software/apps/<name>/<version>` (0.5 to 3 GB, a few minutes) and
every compute server sees it at once. People get a module (`module load qgis`), an entry in the Desktop's
Applications menu, and, for programs with windows, a tile on the dashboard that opens the desktop with the program
started. The tile appears and disappears straight away, without a restart. Octave is pinned to 9.4 because the
conda-forge build of 10.3 lacks some built-in functions.

### MATLAB, Stata, SPSS (your licence)

These need the university's licence, so the portal cannot download them. Install each one with its own installer
into `/software` (for example from `./manage.sh software shell`), pointing it at your licence server, then link it:

```bash
./manage.sh software link matlab /software/matlab/R2025b/bin/matlab R2025b
./manage.sh software link stata  /software/stata18/xstata-mp 18
./manage.sh software link spss   /software/spss/bin/stats 31
```

It gets a tile on the dashboard (a desktop with the program started), a Desktop menu entry and a module.
`./manage.sh software remove matlab` removes the tile and module but leaves the installation in place. Check that
your licence allows use on a server by the number of people you expect (concurrent or named-user licences).

### Job Composer templates

**Jobs > Job Composer > New Job > From Template** offers ready-made batch jobs: a Python script, an R script,
many runs (job array), a container, a GPU job and an Octave (MATLAB-style) script. Each comes with a small working
example. Add your own: a folder in `images/rootfs/server/etc/ood/config/apps/myjobs/templates/` with
`manifest.yml` (name, notes, `script: job.sh`) and the files, then rebuild (CUSTOMISING.md).

## Containers (Apptainer)

[Apptainer](https://apptainer.org) (formerly Singularity) runs containers as the person themselves, never as
root. People run published tools without installing them:

```bash
apptainer exec docker://rocker/tidyverse:4.4 Rscript analysis.R
apptainer pull blast.sif docker://ncbi/blast:2.16.0 && apptainer exec blast.sif blastn -version
```

It is **off by default**. Apptainer needs user namespaces and its own `/proc`, which Docker's default protections
block, so switching it on runs the compute node with Docker's seccomp filter, AppArmor profile and masked system
paths **relaxed** (see `docker-compose.apptainer.yml`). People still work as their own Linux user without root, and
the portal, sign-in and accounts are not affected; but a flaw in the Linux kernel would be easier to exploit from
the compute node than with the default protections. Many university clusters run Apptainer directly on the
server, which is the same trade-off. Decide with your security team, then:

```bash
sudo ./manage.sh containers on      # recreates node1: sessions and jobs running on it stop (it asks first)
sudo ./manage.sh containers off
```

`containers on` checks that Apptainer really works and says why if not. **Ubuntu 24.04 and later** block user
namespaces for unconfined programs; allow them on the server (and on each compute server) first:

```bash
echo 'kernel.apparmor_restrict_unprivileged_userns=0' | sudo tee /etc/sysctl.d/60-apptainer.conf
sudo sysctl --system
```

Images are cached in `/scratch/<user>/.apptainer` (not the home folder, so they do not count against quotas;
`SCRATCH_MAX_DAYS` cleans them up). `.sif` files are unpacked into a temporary folder when they run (Docker has no
FUSE), so the first start of a big image takes a little longer. Extra compute servers use
`docker-compose.node-apptainer.yml` (`node kit` prints the command). GPU containers: `apptainer exec --nv ...`.

## AI assistant in JupyterLab (Campus AI)

JupyterLab includes [Jupyter AI](https://jupyter-ai.readthedocs.io): a chat panel (Jupyternaut) that explains
errors, writes and fixes code, and the `%%ai` notebook command. Connected to the university's own
[Campus AI](https://github.com/data-lab01/campus-ai) server (or any OpenAI-compatible server: vLLM, Ollama),
**code and data stay on campus**. It is **off** until you set an address:

```bash
# .env
CAMPUS_AI_URL=https://ai.umu.ac.ug/api      # Campus AI (Open WebUI): <address>/api ; vLLM or Ollama: <address>/v1
CAMPUS_AI_KEY=sk-...                        # Campus AI: Settings → Account → API keys, of a "research-portal" account
CAMPUS_AI_MODEL=llama3.1:8b                 # a model name exactly as Campus AI lists it
```

then `sudo ./manage.sh setup`. New JupyterLab sessions have the chat (left side bar, speech-bubble icon) and
`%%ai`; sessions already running keep the old setting until restarted. The same address is given to every job and
terminal as `OPENAI_BASE_URL` and `OPENAI_API_KEY`, so the `openai` Python library and tools built on it use
Campus AI without configuration.

* **The key is visible to everyone who uses the portal** (their sessions need it). Make a separate Campus AI
  account for the portal, give it only the models students may use, and set a rate limit in Campus AI.
* Campus AI sees each question but not who asked (all come from the portal's account). Its own logs are governed
  by Campus AI's settings.
* With `CAMPUS_AI_URL` empty, the Jupyter AI extensions are switched off entirely, so nobody pastes an outside AI
  service's key into the portal by accident. People can still install other tools themselves.
* Check from a terminal on the portal: `curl -s -H "Authorization: Bearer $OPENAI_API_KEY" $OPENAI_BASE_URL/models | head`.

## Cloud drives (Google Drive, OneDrive)

Each person can connect their own Google Drive or OneDrive. On the **Desktop**: Applications > Internet >
**Connect Google Drive** (or OneDrive); Firefox opens on the desktop, they sign in and allow access. Then
**Help > Restart Web Server** in the portal, and **Files** shows `gdrive` (or `onedrive`) in the left column:
browse, upload, download and copy between the drive and the research computer. In terminals and jobs:
`rclone copy gdrive:survey-data ./survey-data`.

The connection is stored in the person's home folder (`~/.config/rclone/rclone.conf`, readable only by them),
and only once sign-in has worked: a cancelled attempt leaves nothing behind. If Files shows "Error listing files"
for someone, their `rclone.conf` has a broken entry: they remove it with `rclone config delete gdrive`.
Nothing is shared between people, and the ICT team never sees the drive's password.

**Google Drive needs your own registration**: Google has retired the registration rclone shared between all its
users, so until `GDRIVE_CLIENT_ID` is set, "Connect Google Drive" only tells people to ask the ICT team.
OneDrive works without one, through rclone's shared Microsoft registration, but that is slow under load. Register
the portal (about 15 minutes each), put the IDs in `.env`, then `./manage.sh setup`:

* **Google:** Google Cloud console > a project > enable the Google Drive API > OAuth consent screen (Internal, for
  your Google Workspace) > Credentials > OAuth client ID, type "Desktop app". `GDRIVE_CLIENT_ID`,
  `GDRIVE_CLIENT_SECRET`.
* **Microsoft:** Entra ID > App registrations > New, "Accounts in this organizational directory", redirect URI
  (Mobile and desktop) `http://localhost:53682/`; API permissions Files.ReadWrite.All, offline_access; a client
  secret. `ONEDRIVE_CLIENT_ID`, `ONEDRIVE_CLIENT_SECRET`.

Your Google Workspace or Microsoft 365 administrator may have to allow the app first.

## Account requests

Instead of collecting ID lists, let people ask for an account: `SELF_REGISTRATION=on` in `.env`, then
`sudo ./manage.sh setup`. The sign-in page gets a **Request an account** link to `https://<PORTAL_HOST>/register`:

* People choose student or staff (`SELF_REGISTRATION_ROLES`), and type their ID, name, faculty or course and what
  they need it for. The sign-in address is always `<ID>@ACCOUNT_EMAIL_DOMAIN`, so with e-mail switched on the
  password can only reach the university mailbox of that ID.
* Administrators get an e-mail for new requests (with `SMTP_HOST` set) and see them at the top of the
  Administration page, each with **Approve** and **Reject** buttons (Reject asks for an optional reason). The
  decision is carried out within 30 seconds. Without a mail server the new password appears on the page until you
  click **Dismiss**: hand it over privately.

Or from the command line:

```bash
sudo ./manage.sh requests                          # waiting requests, with a reference each
sudo ./manage.sh requests approve k7m2qx p3h9tc    # make the accounts
sudo ./manage.sh requests reject a8d4wn --reason "Please ask your lecturer to send the class list"
```

Approving makes the account as `add-user` does and e-mails the password to `<ID>@<domain>`; without a mail
server it saves a slip in `out/` to hand over. Rejecting e-mails the reason if there is one. Every decision is
logged in `/accounts/requests-log.jsonl` (in backups).

Check IDs against the student records before approving: anyone can type any ID. The page accepts at most five
requests per hour from one address and 200 waiting in total, ignores robots that fill a hidden field, and runs as
an unprivileged user that can only write request files.

## The Administration page

`https://<your address>/pun/sys/dashboard/custom/admin`, or the **Administration** button for administrators.
It is refreshed every 10 minutes by the controller (`./manage.sh report` refreshes it at once) and shows:

| Part | What it tells you |
|---|---|
| Summary | Servers in service, CPU cores in use, running and waiting jobs, people, CPU hours in 30 days, typical wait |
| CPU hours per day | How busy the computer was over the last 30 days |
| Compute servers | State, cores in use, memory, load; why a server is out of service |
| Use by account | CPU hours per group and project |
| Why jobs are waiting | `Resources` = full (time to add a server); `QOSMax…` = people at their limits |
| Top people | CPU hours and **efficiency** (CPU time used ÷ reserved, finished batch jobs). Red badges are people to talk to: they reserve cores their programs do not use |
| Storage | The biggest folders against their quotas |
| Account requests | Waiting requests with Approve and Reject buttons, and the results of recent decisions |
| Current settings | Limits, storage and features (AI assistant, containers, software, account requests, e-mails) |

A line at the top notes sample accounts and a missing mail server; on a real install sample accounts get a
warning to remove them.

## Usage dashboards (Grafana)

For longer-term reporting (term by term, per department, for funders), switch on Grafana:

```bash
sudo ./manage.sh monitoring on
```

It prints the address (`https://<your address>/grafana/`), the user (`admin`) and a generated password (kept as
`GRAFANA_ADMIN_PASSWORD` in `.env`). The **Research computer usage** dashboard shows CPU hours per day by account,
CPU hours by app, jobs by outcome (completed, failed, out of memory, time limit), waiting times by partition and
the top people, for any time range. It reads Slurm's accounting database directly, so it covers everything since
the portal was installed.

Add accounts for colleagues in Grafana (*Administration → Users*), as *Viewer* unless they should edit dashboards.
Grafana's data (users, your own dashboards) is in the volume `research-portal_grafana` and in backups.
`./manage.sh monitoring off` stops it.

## Printing

The portal has no printing on purpose: the compute servers sit in the server room, and campus printers are behind
the university's own print system. People export PDFs (the guides explain how), download them with Files and
print from their own computers or the campus print service. Nothing to set up.

## Backups

```bash
sudo ./manage.sh backup                    # accounts, passwords, home and project folders, usage history, .env
sudo ./manage.sh backup --without-home     # the same without home folders (when they are backed up elsewhere)
sudo ./manage.sh restore backups/2026-12-05_0230
```

Backups go to `backups/<date>/`; the last 7 are kept (`KEEP_BACKUPS=14 ./manage.sh backup` keeps more). Nightly
at 02:30: `sudo crontab -e` and add

```cron
30 2 * * * cd /opt/research-portal && ./manage.sh backup >> backups/backup.log 2>&1
```

**Copy `backups/` to another machine** (rsync, the university's backup system). A backup on the same disk does
not survive a disk failure. Restoring stops running sessions and jobs.

## Updates

```bash
cd /opt/research-portal
sudo ./manage.sh backup
sudo docker run --rm -v /opt/research-portal:/kit wamarobert/research-portal:1.3.0 get-kit   # new kit files
# compare .env with the new .env.example; set PORTAL_VERSION=1.3.0 in .env
sudo ./manage.sh update
```

`get-kit` never touches `.env`, accounts or files; replaced kit files are kept as `<name>.previous`. Read
`CHANGELOG.md` first.

## Monitoring

`sudo ./manage.sh status` checks every service, the compute node, jobs, disk space, leftover slip files and the
last backup. `sudo ./manage.sh jobs` lists running and waiting jobs, `sudo ./manage.sh logs portal` (or
`controller`, `node1`, `dex`, `caddy`, `db`) shows recent messages.

The dashboard's **System Installed App → Active Jobs** shows everyone's jobs to staff and students alike (names
and resources, not files).

## Certificates

With `CADDY_TLS=internal`, Caddy makes its own certificate authority. Browsers warn until it is trusted. Copy the
root certificate and install it on campus computers (or through group policy):

```bash
sudo docker compose cp caddy:/data/caddy/pki/authorities/local/root.crt ./research-portal-root.crt
```

With an e-mail address in `CADDY_TLS`, Caddy gets a free Let's Encrypt certificate and renews it automatically.

## Troubleshooting

| Problem | What to do |
|---|---|
| "You don't have a research computing account yet" after signing in | The sign-in e-mail does not match an account. `list-users` shows the addresses; with SSO, check the domain and that the IdP sends the e-mail |
| "That e-mail address and password do not match" | Typo, or a new password not active yet: `sudo ./manage.sh sync` |
| A session stays "Queued" | The server is full or the person is at their limit. `sudo ./manage.sh jobs`; the REASON column says why (`Resources`, `QOSMaxCpuPerUserLimit`, …) |
| A session starts and stops at once | Open the session's link on the "My Interactive Sessions" page, or read `~/ondemand/data/sys/dashboard/batch_connect/sys/<app>/output/<id>/output.log` in the person's home |
| `status` says the compute node is `drain` or `down` | `sudo ./manage.sh logs node1`, fix the cause, then `sudo ./manage.sh node resume` |
| An extra compute server stays `down` | On it: `sudo docker compose -f docker-compose.node.yml --env-file node.env logs`. Usually the firewall (ports 6817/6818), a different `munge.key`, or the clocks differ (use NTP). Then `sudo ./manage.sh node resume node2` |
| No job e-mails | `sudo ./manage.sh mail-test <address>`; then the controller's `/var/log/slurm/mail.log` |
| "Cannot start: your home folder is over its storage quota" | The person deletes files (Files app); then `sudo ./manage.sh quota measure`. Or give more: `quota set` |
| The Administration page says the first report is being prepared | Wait 10 minutes or `sudo ./manage.sh report`; only administrators see it (`admin list`) |
| Grafana shows "Bad gateway" | `sudo ./manage.sh monitoring on` (it was off), then `sudo ./manage.sh logs grafana` |
| Browser warns about the certificate | See [Certificates](#certificates) |
| The portal is slow for everyone | `sudo ./manage.sh status` (memory, disk); `docker stats` shows which container is busy |
| `module: command not found` in a batch script | Start the script with `#!/bin/bash` (not `sh`): `module` comes with bash |
| A module is missing for people | `sudo ./manage.sh software` lists what they see; module files must be in `/software/modulefiles/<name>/<version>.lua` (or Tcl) and readable |
| "Containers (Apptainer) are not available" | `sudo ./manage.sh status` says why. Off: `containers on`. On but refused: see [Containers](#containers-apptainer) (Ubuntu 24.04) |
| The Jupyter AI chat answers with an error | Check `CAMPUS_AI_URL` (Campus AI needs `/api` at the end, vLLM/Ollama `/v1`), the key and the exact model name; test with the `curl` line in [AI assistant](#ai-assistant-in-jupyterlab-campus-ai) from a portal terminal |
| No chat panel in JupyterLab | `CAMPUS_AI_URL` is empty, or the session started before `setup`: start a new session |
| `/register` says requests are not open | `SELF_REGISTRATION=on` in `.env`, then `sudo ./manage.sh setup` |
| Changed `.env` but nothing happened | `sudo ./manage.sh setup` (or `restart` for the settings marked so in [All settings](#all-settings)) |

## Security notes

* Only Caddy is reachable from outside (ports 80/443). Everything else talks on a private Docker network.
* Sign-in goes through Dex and OpenID Connect; Open OnDemand accepts only e-mail addresses in your domain that
  belong to an existing account.
* Each person's sessions and files run under their own Linux account; home folders are private (`700`), project
  folders are shared with the project group only.
* The terminal reaches the compute node with a per-person SSH key made when the account is created; password
  login is switched off.
* Sessions (JupyterLab, VS Code, RStudio) are protected by a one-time password and reached only through the portal.
* Apptainer is off by default; switching it on relaxes Docker's protections for the compute node only (see
  [Containers](#containers-apptainer)). The Campus AI key is readable by portal users: use a dedicated account.
* The account request page runs as an unprivileged user without access to accounts, passwords or settings.
* `.env`, `out/` and `backups/` contain secrets: they are readable by root only. Delete slip files after use.
* Report security problems privately (see `SECURITY.md`).

## Command reference

Run `sudo ./manage.sh` without arguments for the list. Everything `manage.sh` does goes through the `rp` tool in
the controller; you can also call it directly: `sudo docker compose exec controller rp --help`.
