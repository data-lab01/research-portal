# Lecturer guide

How to use the research computer for a course: notebooks or RStudio in the lab, without installing anything on
lab computers or students' laptops.

## Getting accounts for a class

Send the ICT team the class list: one student ID per line, optionally with the name:

```text
2024-B021-10123, Achieng Sarah
2024-B021-10124, Okello Brian
```

They create the accounts and give you **printable slips** (address, sign-in e-mail, password), one per student.
Hand them out in the first lab. Ask for a **course project** at the same time (e.g. `sta2101`) if you want a shared
folder for course materials.

## Sharing materials

* **Course project folder** (`/projects/sta2101`): ask the ICT team to create the project with you as owner and add
  the students. Everyone in it can read and write; put materials in a `materials/` sub-folder and ask students to
  copy (not edit) them into their home folder: in a terminal `cp -r /projects/sta2101/materials ~/sta2101`.
* **Git**: put notebooks on GitHub or the university's GitLab; students clone them in a terminal or in JupyterLab
  (Git → Clone a Repository).
* **Upload**: students can upload files you send them with **Files** on the dashboard.

## Running a lab session

* Ask students to start their session at the **beginning** of the lab with the suggested settings (1 core, 2 GB,
  2 hours): 30 students then need 30 cores at most, and usually much less.
* For a large class, warn the ICT team the week before so they can check the limits; students may run up to
  `STUDENT_MAX_CPUS` cores each (4 by default).
* At the end: "Save, then **Delete** your session on My Interactive Sessions".
* A student whose session stays "Queued" probably has an old session running: My Interactive Sessions → Delete.

## Software

Python 3 (pandas, NumPy, SciPy, scikit-learn, matplotlib, seaborn, statsmodels, sympy), R with R Markdown, Quarto
through RStudio, LaTeX (basic) and pandoc, Git, VS Code, and a Linux desktop for programs with windows. Students can install extra Python and R packages for
themselves (see the student guide). If the whole class needs a package, ask the ICT team to add it to the image:
it is then ready for everyone at once (see `CUSTOMISING.md`).

## Assessment

The research computer keeps students' work in their home folders, which only they can open. Collect assignments
through your usual system (upload to the LMS, or a Git repository). The ICT team can see job history (who used how
much computing, when) but not as a substitute for academic integrity procedures.

## Your own research

As staff you have higher limits (16 cores, 64 GB by default), batch jobs of up to 3 days and research projects
with their own fair share: see the [researcher guide](RESEARCHER-GUIDE.md).
