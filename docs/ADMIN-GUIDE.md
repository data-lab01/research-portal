# Administrator guide

For the ICT team that installs and runs the Research Computing Portal. Every command runs on the server, in the
install folder (`/opt/research-portal` unless you chose another), as root.

* [Before you start](#before-you-start) · [Sizing](#sizing) · [Install](#install)
* [Accounts](#accounts) · [Projects](#projects) · [Single sign-on](#single-sign-on)
* [Fair sharing and limits](#fair-sharing-and-limits) · [GPUs](#gpus) · [Storage](#storage)
* [Backups](#backups) · [Updates](#updates) · [Monitoring](#monitoring) · [Troubleshooting](#troubleshooting)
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
sudo docker run --rm -v /opt/research-portal:/kit wamarobert/research-portal:1.1.0 get-kit
cd /opt/research-portal
sudo bash install.sh
```

Unattended (for scripts and configuration management):

```bash
sudo bash install.sh --yes --name "Uganda Martyrs University, Nkozi" --host research.umu.ac.ug \
     --domain umu.ac.ug --contact "the ICT help desk, ict@umu.ac.ug" --admin gnamuli
```

The installer writes `.env` (readable by root only) with fresh secrets, starts the services, waits for the
scheduler and creates a first staff account for you. To try the portal on a laptop or test server, use
`--host localhost` and open `https://localhost`.

Every setting is explained in `.env`. After changing it, run `sudo ./manage.sh restart`.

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

   This registers `node2`, restarts the scheduler (running jobs keep running) and creates `nodes/node2/`.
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
sudo docker run --rm -v /opt/research-portal:/kit wamarobert/research-portal:1.2.0 get-kit   # new kit files
# compare .env with the new .env.example; set PORTAL_VERSION=1.2.0 in .env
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
| Browser warns about the certificate | See [Certificates](#certificates) |
| The portal is slow for everyone | `sudo ./manage.sh status` (memory, disk); `docker stats` shows which container is busy |
| Changed `.env` but nothing happened | `sudo ./manage.sh restart` |

## Security notes

* Only Caddy is reachable from outside (ports 80/443). Everything else talks on a private Docker network.
* Sign-in goes through Dex and OpenID Connect; Open OnDemand accepts only e-mail addresses in your domain that
  belong to an existing account.
* Each person's sessions and files run under their own Linux account; home folders are private (`700`), project
  folders are shared with the project group only.
* The terminal reaches the compute node with a per-person SSH key made when the account is created; password
  login is switched off.
* Sessions (JupyterLab, VS Code, RStudio) are protected by a one-time password and reached only through the portal.
* `.env`, `out/` and `backups/` contain secrets: they are readable by root only. Delete slip files after use.
* Report security problems privately (see `SECURITY.md`).

## Command reference

Run `sudo ./manage.sh` without arguments for the list. Everything `manage.sh` does goes through the `rp` tool in
the controller; you can also call it directly: `sudo docker compose exec controller rp --help`.
