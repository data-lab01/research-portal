# Student guide

The research computer gives you JupyterLab, RStudio, VS Code and a Linux desktop in your web browser, running on the university's
servers. Nothing to install, and your files are kept between sessions.

## Signing in

1. Open the address on your account slip, e.g. `https://research.umu.ac.ug`.
2. Type your **university e-mail**: your student ID followed by the university's domain, e.g.
   `2024-B021-10123@umu.ac.ug`, and the **password** from the slip (e.g. `kq7m-xh3p-t9fd`, dashes included).
   If your university uses single sign-on, choose its button and sign in as you do for e-mail.
3. You see the dashboard.

Forgotten password? The ICT help desk gives you a new one (bring your student ID). Keep your slip private.

## Starting JupyterLab, RStudio or VS Code

1. On the dashboard, click **JupyterLab** (or RStudio, or VS Code).
2. Choose how long you need it (hours), how many CPU cores and how much memory. The suggested values (1 core,
   2 GB) are right for most class work. Asking for more does not make most notebooks faster, and big requests
   wait longer.
3. Click **Launch**. The session is "Queued", then "Starting", then "Running" (usually under a minute).
4. Click **Open JupyterLab**. It opens in a new tab.

If VS Code or RStudio ever asks for a password (for example after you reload its tab), use the session password
shown under the Open button on the "My Interactive Sessions" page, not your portal password; or simply click the
Open button again.

You can close the tab and come back later: the session keeps running until its hours are used up or you click
**Delete** on the "My Interactive Sessions" page. **Delete your session when you finish**, so others can use the
computer.

If your session stays "Queued", the computer is busy or you already have sessions running (students may use up to
4 cores at a time). Delete a session you no longer need, or wait.

![Starting a session](images/session-form.png)

## The Linux desktop

Some programs have windows rather than a notebook or a command line. Click **Desktop**, choose the hours, cores
and memory, **Launch**, then **Launch Desktop**: a full Linux desktop opens in a new tab, with a file manager
(your home folder), a terminal, a text editor and Firefox. Copy and paste between your computer and the desktop
through the clipboard in the side panel (the small arrow on the left edge). Closing the tab does not stop the
desktop; **Delete** the session when you finish.

## Your files

* Your **home folder** (`/home/<your username>`) is private and is kept between sessions. JupyterLab, RStudio and
  VS Code all open it.
* **Files** on the dashboard is a file manager: upload and download files (also whole folders as a zip), create
  folders, edit text files.
* Group or course folders, if you are a member, are under `/projects`.
* `/scratch` is fast temporary space for big intermediate files. It is not backed up and may be cleared.

**How much space you have.** The "Your account" panel on the dashboard shows how much of your home folder quota
you use (for students usually 20 GB). Near the quota you get an e-mail; far above it, new sessions and jobs cannot
start until you delete or download files (Files shows folder sizes). Files in `/scratch` that you have not changed
for two weeks are deleted automatically.

**Save your work often** and keep a copy of important work elsewhere (download it, or use Git). When a session's
hours are up, it stops, and unsaved changes are lost.

## Notebooks

The **Python 3** kernel has pandas, NumPy, SciPy, scikit-learn, matplotlib, seaborn, statsmodels, sympy and
openpyxl. The **R** kernel runs R. To add a Python package for yourself:

```python
%pip install --user wordcloud
```

then restart the kernel (Kernel → Restart Kernel). In R: `install.packages("janitor")` (installs into your home
folder the first time it asks).

## The terminal

**Clusters → Research computer Shell Access** opens a terminal on the computer. Useful commands:

```bash
squeue --me          # your sessions and jobs
nproc                # CPU cores you can see
python3 --version    # or: R --version
```

## Long calculations

A calculation that runs for hours does not need an open browser: write it as a script and submit it as a **batch
job** (Jobs → Job Composer). Your lecturer or the researcher guide explains how. When the job finishes you may
get an e-mail saying how much of the computer it used, with tips for asking for the right amount next time.

## Fair use

The computer is shared by everyone at the university. Ask only for what you need, delete sessions when you finish,
and do not run anything unrelated to your studies. Work done on the research computer is subject to the
university's ICT and academic integrity rules.

## Getting help

The help contact is shown on the dashboard. When you report a problem, say what you clicked, what you expected and
what happened (a screenshot helps), and the session ID if there is one.
