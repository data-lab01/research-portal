# Maintaining the Research Computing Portal

For whoever builds the images and releases new versions, or wants to change how the portal works inside.

## Repository layout

```
docker-compose.yml        the services; docker-compose.gpu.yml adds NVIDIA GPUs to node1
docker-compose.node.yml   an extra compute server (node2 …); docker-compose.node-gpu.yml adds its GPUs
Caddyfile                 HTTPS front door: /dex/* to Dex, /grafana* to Grafana, everything else to the portal
monitoring/               Grafana provisioning and the usage dashboard (used with ./manage.sh monitoring on)
.env.example              every setting, explained
install.sh, manage.sh     the installer and the everyday administration script
branding/                 the institution's own logo.png and welcome.md (empty in the repository)
sync-kit.sh               copies the kit into images/kit/ (run before building)
images/
  Dockerfile              stages: slurm-build, base, test, server, node
  patches/                patches applied to the Slurm source (see patches/README.md)
  get-kit                 copies the kit out of the server image
  tests/test_rp.py        unit tests, run during the build
  rootfs/common/          entrypoint and account sync, in both images
  rootfs/server/          portal + controller: rp tool, Open OnDemand config, apps, public pages, sign-in theme
  rootfs/node/            compute node start script, vncserver wrapper (Desktop app)
docs/                     guides
```

## How it works inside

* **One server image, two roles.** `controller` and `portal` run the same image (`wamarobert/research-portal`)
  with a different command; `node1` runs `wamarobert/research-portal-node`. `rp-entrypoint <role>` starts the
  right script in `/usr/local/sbin/`.
* **Configuration is generated at every start** from `.env`: the controller writes `slurm.conf`, `cgroup.conf`,
  `gres.conf` and `slurmdbd.conf` into the shared `slurm-conf` volume and creates the munge key; the portal writes
  Open OnDemand's `ood_portal.yml` (and runs `update_ood_portal`), the OpenID Connect settings, the cluster file,
  dashboard layout, welcome text and public pages. Editing those files inside a container is undone at the next
  start: change the scripts or `.env` instead.
* **Accounts** are stored by `rp` (Python, `rootfs/server/usr/local/bin/rp`) in the `accounts` volume:
  `users.json` and `projects.json` are the source; `passwd`, `group` and `shadow` are generated from them and
  merged into every container's `/etc` by `rp-sync-accounts` (every 15 seconds, or at once through
  `manage.sh sync`). UIDs start at 20100, project groups at 21000.
* **Sign-in**: `rp` writes Dex's configuration (`/dex/config.json`, JSON is valid YAML) with bcrypt password
  hashes and the optional SSO connector, plus the themed web pages. Dex reads it at start, so password changes
  need a Dex restart (`manage.sh` does it). Apache's mod_auth_openidc talks to Dex: the browser goes to
  `https://<host>/dex/auth`, while token and key requests go directly to `http://dex:5556` on the private
  network. The `email` claim is the remote user; `rp-user-map` maps it to the Linux account (Open OnDemand
  passes it URL-escaped).
* **HTTPS inside**: Apache listens on 443 with a self-signed certificate made at each start, and Caddy connects
  to it with `tls_insecure_skip_verify` on the private network. Open OnDemand derives `https` for its own links
  and its CSRF origin check from Apache's connection, so plain HTTP behind Caddy does not work.
* **Interactive apps** reach the node through Open OnDemand's `/node/<host>/<port>` (JupyterLab) and
  `/rnode/<host>/<port>` (VS Code, RStudio) proxies; `host_regex` allows only `node[0-9]+`.
* **Slurm in containers**: no systemd and no cgroups, so `CgroupPlugin=disabled`, `proctrack/linuxproc`, no task
  plugin (no CPU pinning), and `JobAcctGatherParams=OverMemoryKill` for memory limits. `slurmd` loads the user's
  login environment inside new PID/mount namespaces, which Docker forbids without extra privileges; the patch in
  `images/patches/` makes it fall back to `fork`, as Slurm already does where namespaces are switched off.
* **Job e-mails**: `MailProg=/usr/local/sbin/rp-mail` (Python). Slurm calls it as `SlurmUser`; it forks, waits
  `MAIL_DELAY_SECONDS` (20) for accounting to record the job's final numbers, reads them with `sacct`, writes the
  efficiency advice and sends through `SMTP_*` (from `/etc/rp/mail.conf`, generated from `.env`). Addresses come
  from `/accounts/emails`, written by `rp`. `job_submit.lua` turns on END and FAIL for batch jobs that asked for
  nothing (not for jobs named `sys/dashboard/…`, the portal's sessions).
* **Extra compute servers**: `rp node add` writes `/accounts/nodes.json`; the controller turns it into `NodeName`
  lines and the partitions' node lists at start. Slurm runs "configless" (`SlurmctldParameters=enable_configless`):
  an extra server's `slurmd --conf-server <controller>:6817` downloads the configuration, so it only needs the
  munge key. `rp-sync-accounts` adds `nodeN` to `/etc/hosts` in the portal so its proxy can reach sessions.
* **Desktop**: Open OnDemand's `vnc` template; `rootfs/node/usr/local/bin/vncserver` adapts TigerVNC 1.15 (which
  starts through a session wrapper and rejects `-log`) to what the template expects.
* **Reports, quotas, administrators**: the controller runs `rp report` every 10 minutes (`/accounts/report.json`,
  mode 640, group `rp-admins`, from `sacct`, `sinfo`, `squeue`) and `rp measure` hourly (`du` of every home and
  project folder into `/accounts/storage.json`; names above `QUOTA_BLOCK_PERCENT` into `/run/rp-over-quota`, which
  `job_submit.lua` checks). The Administration page is an Open OnDemand custom page (`custom_pages.admin` in
  `ondemand.d/rp.yml`) with the widget `_rp_admin.html.erb`, which renders only for members of `rp-admins`.
* **Grafana** (profile `monitoring`) reads `slurm_acct_db` with the `slurm` database user (the MariaDB root
  password is random and unknown). The dashboard JSON in `monitoring/dashboards/` uses `campus_job_table`
  (`ClusterName=campus`); CPU counts come from `tres_alloc` (`1=<cpus>,...`).
* **Shutdown**: `rp-controller` traps SIGTERM and stops slurmctld, then slurmdbd, so the job list is saved
  (`stop_grace_period: 60s`). `rp-portal` clears stale per-user nginx (PUN) files at start.
* **Session settings (1.3)**: `rp setup` writes `/accounts/session-env` (MODULEPATH, BASH_ENV for Lmod, the Campus
  AI address and key, cloud-drive client IDs). Jobs get it through Slurm's `TaskProlog=/usr/local/sbin/rp-task-prolog`,
  terminals through `/etc/profile.d/zz-rp-session.sh`. `rp-sync-accounts` on each node re-runs
  `rp-jupyter-ai-config` when the file changes: it writes Jupyter AI's server settings, or disables Jupyter AI's
  extensions when `CAMPUS_AI_URL` is empty. `rp-jupyter-ai-user` (run by the JupyterLab template) fills in the
  campus model in a person's own Jupyter AI settings when they have none.
* **Software (1.3)**: Lmod with `/software/modulefiles` (shared volume or `SOFTWARE_PATH`) and the built-in
  `/opt/rp/modulefiles`. node1 writes the Module Browser's list (`/software/.rp-modules/campus.json`, Lmod
  `spider -o spider-json`) every 10 minutes. `rp-app` (node) installs catalogue programs with micromamba (downloaded
  once into `/software/.rp-apps`) into `/software/apps/<name>/<version>/env`, with wrappers that source the
  environment's activation scripts, a module, a menu entry in `/software/share/applications` and, for programs with
  windows, a link `/software/.rp-portal/rp_<name>` to `/var/www/ood/apps/rp-catalog/rp_<name>` in the portal. The
  portal's `apps/sys/rp_<name>` are links into `/software/.rp-portal`, so a tile exists only while its program is
  installed; the dashboard initializer `initializers/rp.rb` drops Open OnDemand's 6-hour app cache when that
  folder's time changes. The catalogue apps share the Desktop's form and template; `script.sh.erb` reads the app
  name from `SLURM_JOB_NAME` and starts `/software/apps/<name>/current/rp-start` (or LibreOffice).
* **Containers (1.3)**: Apptainer, unprivileged, with the FUSE helpers removed so SIF images are unpacked into a
  temporary sandbox. `docker-compose.apptainer.yml` relaxes seccomp, AppArmor and masked paths for node1;
  `rp-node` tests user namespaces at start and writes the reason to `/run/rp-apptainer-off` when they fail, which
  the `/usr/local/bin/apptainer` wrapper prints.
* **Account requests (1.3)**: `rp-register` (Python standard library, port 8090 on the controller, as user
  `rpreg` with an empty environment) serves `/register` through Caddy and writes `/accounts/requests/<id>.json`.
  The Administration page's buttons save `~/.rp-decisions/<id>.approve|reject` through Open OnDemand's files API
  (as the administrator); the controller runs `rp requests apply` every 30 seconds, checks that the file's owner is
  in `rp-admins`, carries out the decision and writes the result to `~/.rp-decisions/done/`.
* **Files shortcuts and cloud drives (1.3)**: `initializers/rp.rb` adds each readable `/projects/*` and `/scratch`
  to the Files app. `remote_files_enabled` shows the person's rclone remotes; `rp-connect-drive` (node, from the
  Desktop menu) runs `rclone config create`, which signs in through Firefox on the desktop.
* **Fair share**: `priority/multifactor` with a 7-day half-life; accounts `students`, `staff`, `research` (parent
  of the project accounts); QOS `student` and `staff` carry the per-person limits. `rp setup` (run at every
  controller start) applies the values from `.env`.

## Building

```bash
./sync-kit.sh
docker build --target test images                                   # unit tests only
docker build --target server -t research-portal:dev images
docker build --target node -t research-portal-node:dev images        # 20-30 minutes the first time (R packages)
```

Try a build: copy the kit to a test folder, `cp .env.example .env`, set `PORTAL_HOST=localhost`, the three
secrets, and `PORTAL_IMAGE=research-portal`, `NODE_IMAGE=research-portal-node`, `PORTAL_VERSION=dev`; then
`docker compose up -d` and open `https://localhost`.

Releasing (multi-architecture):

```bash
docker buildx build --platform linux/amd64,linux/arm64 --target server -t wamarobert/research-portal:1.1.1 --push images
docker buildx build --platform linux/amd64,linux/arm64 --target node -t wamarobert/research-portal-node:1.1.1 --push images
```

or push a tag `v1.1.1`: the GitHub workflow builds and pushes both images when the repository has the
`DOCKERHUB_USERNAME` and `DOCKERHUB_TOKEN` secrets. Update the version in `install.sh`, `get-kit`,
`.env.example` (`PORTAL_VERSION`), `docker-compose.yml` defaults, the docs and `CHANGELOG.md`.

## Upgrading the parts

| Part | Where | Notes |
|---|---|---|
| Slurm | `ARG SLURM_VERSION` in `images/Dockerfile` | Check `images/patches/` still applies (the build stops if not). Upgrade at most two major versions at a time; slurmdbd converts the database on first start: back up first |
| Open OnDemand | the `ondemand-release-web-4.2` URL and Ruby/Node.js module versions in the server stage | Read the release notes for changes to `ood_portal.yml` options and dashboard settings; re-test sign-in and apps |
| Dex | image tag in `docker-compose.yml` and the `COPY --from=ghcr.io/dexidp/dex:…` line | Compare `templates/password.html`, `login.html`, `header.html` with upstream |
| code-server, RStudio | `ARG CODE_SERVER_VERSION`, `ARG RSTUDIO_VERSION` | RStudio Server has no ARM build for RHEL 9 |
| Python and R packages | node stage | Unpinned: a rebuild takes current versions |
| MariaDB, Caddy | `docker-compose.yml` | |

## Testing checklist before a release

1. `docker build --target test images` passes.
2. Fresh install with `install.sh --yes --host localhost …` in a clean folder.
3. `manage.sh add-users student` with a small list; slips look right.
4. Sign in as a student; dashboard shows the limits panel.
5. Start JupyterLab, VS Code (and RStudio on x86_64); open each; run a cell / a terminal command.
6. Terminal app: `squeue --me` works.
7. Submit a batch job from the Job Composer; it completes.
8. `manage.sh project create` + `add`; the member sees `/projects/<name>` in a new session.
9. A request above the student limit waits with reason `QOSMaxCpuPerUserLimit`.
10. `manage.sh backup`, `restore`; `manage.sh update`; `get-kit` into an existing folder keeps `.env` and branding.
11. Desktop app: launch, open, a terminal on the desktop works, no pop-ups.
12. Job e-mails against a test mail server (e.g. Mailpit): a batch job that wastes cores gets advice; a portal session
    sends nothing; `~/.no-job-emails` stops them; `manage.sh mail-test` works.
13. A second compute server (`node add`, then the node compose file): it becomes `idle`, takes jobs and sessions.
14. `install.sh --yes --host localhost --demo` in an empty folder; the four sample logins from the README work.
15. Administration page as an administrator (and refused for a student); `monitoring on` and the Grafana dashboard.
16. A tiny quota (`quota set <user> 0.01`, a 25 MB file, `quota measure`): `sbatch` is refused with the message;
    after deleting the file and measuring again it is accepted.
17. `docker compose restart controller` with jobs queued and running: they are all still there afterwards.
18. `docker compose restart portal`: people signed in before can continue (no "Service Unavailable").
19. New screenshots if the look changed (all 1440 × 900).
20. (1.3) `module load python/3.12` in a batch job; `apptainer exec docker://alpine cat /etc/os-release` with
    containers on; `./manage.sh software add gnuplot`, its module loads, `remove` takes it away; a program with
    windows gets a tile at once and opens on the desktop; LibreOffice opens.
21. (1.3) With `CAMPUS_AI_URL` set: Jupyternaut answers in a new chat (also for a person who used JupyterLab before).
22. (1.3) `/register` makes a request; Approve and Reject on the Administration page work within 30 seconds.
23. (1.3) Job Composer → From Template lists the six templates; the Python and R ones complete.
