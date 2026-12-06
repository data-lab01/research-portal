# Researcher guide

For staff and postgraduate researchers who run longer or larger calculations: batch jobs, projects, GPUs, software
modules, containers and the AI assistant. The interactive apps work as in the [student guide](STUDENT-GUIDE.md).

## The computer

One compute node, `node1`, runs everything. The dashboard's account panel shows your limits. Defaults for staff:
up to 16 CPU cores and 64 GB of memory at a time, 20 jobs, interactive sessions up to 8 hours, batch jobs up to
3 days. Your ICT team may have set different values.

Partitions (queues):

| Partition | For | Time limit |
|---|---|---|
| `interactive` (default) | JupyterLab, RStudio, VS Code sessions, short tests | 8 hours |
| `batch` | Scripts that run without you | 3 days |

## Batch jobs

Write a script, submit it, close the browser; the result is in your folder when it finishes.

```bash
#!/bin/bash
#SBATCH --job-name=cassava-gwas
#SBATCH --partition=batch
#SBATCH --cpus-per-task=8
#SBATCH --mem=32G
#SBATCH --time=1-12:00:00          # 1 day 12 hours; jobs are stopped at this time
#SBATCH --output=%x-%j.out         # name-jobid.out in the folder you submitted from
#SBATCH --account=genomics2026     # optional: charge a project (see below)

source /opt/jupyter/bin/activate   # the Python environment of the notebooks; or your own (below)
python analysis.py --threads "$SLURM_CPUS_PER_TASK"
```

Submit from the terminal (**Clusters → Research computer Shell Access**):

```bash
sbatch job.sh            # prints the job ID
squeue --me              # waiting (PD) or running (R); the last column says why a job waits
scancel 1234             # stop a job
sacct -j 1234 --format=jobid,state,elapsed,maxrss,cputime   # after it ran: time and memory used
```

When the job ends you get an **e-mail** (if the university has switched them on) with the run time, the cores
and memory you reserved against what the job really used, and advice for next time. Use it to size the next run:
smaller, accurate requests start sooner. To get e-mails elsewhere or also at the start, add
`#SBATCH --mail-user=you@example.org` or `#SBATCH --mail-type=BEGIN,END,FAIL`. To stop them, create an empty file:
`touch ~/.no-job-emails`.

Submit with the **Job Composer** on the dashboard: Jobs → Job Composer → New Job → **From Template**, pick one
(Python script, R script, many runs as a job array, container, GPU job, Octave/MATLAB-style script), edit the
script and the example file, then Submit. **Active Jobs** shows all jobs.

Tips:

* Use `$SLURM_CPUS_PER_TASK` for the number of threads. The scheduler reserves the cores you ask for but, on this
  system, does not stop a program from using more: please match threads to the request.
* Memory is enforced: a job using more than `--mem` is stopped. The job e-mail (or `sacct ... maxrss`) tells you
  what a previous run needed; ask for that plus 20–30 %.
* Shorter time limits start sooner when the computer is busy (the scheduler fits them into gaps).
* Job arrays run the same script on many inputs: `#SBATCH --array=1-50` and `$SLURM_ARRAY_TASK_ID`.
* Use `/scratch` for large temporary files (fast, not backed up) and write results to your home or project folder.

## Projects and fair share

A project (ask the ICT team: name, title, owner, members) gives you:

* `/projects/<name>`: a folder shared by the members only;
* a Slurm account with its own **fair share**. When the computer is busy, waiting jobs are ordered by how much
  each group and person used recently (usage counts half after 7 days). Charging project work to the project
  account (`--account=<name>`) keeps it separate from your teaching use.

`sshare -u $USER` shows your current standing (FairShare near 1 = high priority).

## Programs with windows

The **Desktop** app gives you a Linux desktop (Xfce) in the browser, running on a compute server, for software
that has a graphical interface. Always there: **LibreOffice**, **Inkscape** and **GIMP** (figures, posters), a PDF
viewer, Firefox and a file manager. Added by the ICT team on request: **QGIS** (GIS), **GNU Octave**
(MATLAB-compatible), **ParaView** (3D and large-data visualisation) and **gnuplot**; each then has its own button
on the dashboard that opens the desktop with the program started, and a module (`module load qgis`) for batch jobs.
Other programs: as modules (`module avail`) or containers. Ask for enough cores and memory in the form: ParaView and QGIS on big data like
4 cores and 16 GB. Start it like the other apps; **Launch Desktop** opens it in a new tab. Start your program from **Applications** or from the terminal on
the desktop. The noVNC side panel (the arrow on the left) has full-screen, clipboard and quality settings.

### Printing

There are no printers on the research computer: export a PDF (LibreOffice: File > Export as PDF; Firefox:
Print > Save to PDF; R Markdown, Quarto or LaTeX output), download it with **Files** and print it from your own
computer or the campus print service. Batch jobs can write PDFs directly (matplotlib `savefig("fig.pdf")`, R
`pdf()`).

## GPUs

If the computer has GPUs, the session forms show a GPU choice, and batch jobs ask for them:

```bash
#SBATCH --gres=gpu:1
```

`nvidia-smi` inside the job shows the GPU you were given. GPU frameworks are best installed in your own
environment (next section); `pip install torch` picks a CUDA build that matches the driver for most systems.

## Software modules

Software the ICT team installed for everyone is in **modules**:

```bash
module avail                 # what is installed
module load samtools/1.21    # use it; "module load samtools" picks the default version
module list                  # loaded now
module purge                 # unload everything
```

In a batch script, load modules after the `#SBATCH` lines (the script must start with `#!/bin/bash`):

```bash
#!/bin/bash
#SBATCH --job-name=align --partition=batch --cpus-per-task=8 --mem=16G --time=06:00:00
module load bwa samtools
bwa mem -t "$SLURM_CPUS_PER_TASK" ref.fa reads.fq | samtools sort -o aligned.bam
```

Need something that is not there? Ask the ICT team: most research packages can be added in an afternoon. A lab can
also keep its own modules in its project folder: `module use /projects/<name>/modulefiles`.

## Containers (Apptainer)

If your ICT team switched containers on, run published container images without installing anything, as
yourself (no root):

```bash
apptainer exec docker://rocker/tidyverse:4.4 Rscript analysis.R            # straight from Docker Hub
apptainer pull blast.sif docker://ncbi/blast:2.16.0                        # keep a copy
apptainer exec blast.sif blastn -query q.fa -db nt -out hits.txt
apptainer exec --nv pytorch.sif python train.py                            # with the job's GPU
```

Your home, project folders and `/scratch` are available inside the container. Downloaded images are cached in
`/scratch/<you>/.apptainer`. Containers make results reproducible: put the image name and version in your
methods section. Images built elsewhere (`apptainer build` needs root) can be copied in as `.sif` files.

## AI assistant (Jupyter AI)

If your university connected its Campus AI server, JupyterLab has an AI chat (the speech-bubble icon in the left
side bar) and the `%%ai` command in notebooks; questions go to the university's own server, not to an outside
company. Scripts can use it too: `OPENAI_BASE_URL` and `OPENAI_API_KEY` are set in every session and job, so

```python
from openai import OpenAI
import os
reply = OpenAI().chat.completions.create(model=os.environ["CAMPUS_AI_MODEL"],
                                         messages=[{"role": "user", "content": "Summarise: ..."}])
print(reply.choices[0].message.content)
```

works without configuration. Check AI output like any other source, and follow your university's rules on AI in
research and on personal or confidential data.

## Your own software environment

The notebook environment (`/opt/jupyter`) is shared and read-only. Make your own with Python's venv:

```bash
python3.12 -m venv ~/envs/gwas
source ~/envs/gwas/bin/activate
pip install polars pysam scikit-allel
pip install ipykernel && python -m ipykernel install --user --name gwas --display-name "Python (gwas)"
```

The last line makes the environment appear as a kernel in JupyterLab. For R, `install.packages()` installs into
your home folder. For conda users: install Miniforge into your home folder
(`bash Miniforge3-Linux-$(uname -m).sh -b -p ~/miniforge3`). Software everyone needs can be installed as a module
by the ICT team.

## Good practice

* Test with a short, small job before submitting a long one.
* Keep data, code and results apart; use Git for code.
* Home and project folders are backed up nightly (if your ICT team set this up); `/scratch` is not.
* Large shared datasets: ask the ICT team for a project folder rather than copying the data into many homes.
* Credit the university's research computing facility in publications if your institution asks for it.
