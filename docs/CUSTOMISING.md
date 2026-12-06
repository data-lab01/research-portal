# Customising the portal

Most changes need no programming: a setting in `.env` or a file in `branding/`, then `sudo ./manage.sh restart`.

## Name, colour, help contact

In `.env`:

```ini
INSTITUTION_NAME="Uganda Martyrs University, Nkozi"   # dashboard, sign-in page, slips
BRAND_COLOUR="#1d4f91"                                # header, buttons, sign-in page (#rrggbb)
SUPPORT_CONTACT="the ICT help desk, ict@umu.ac.ug, Block C room 4"
```

## Logo

Put `branding/logo.png` (about 160 × 40 pixels or square, transparent background). It replaces the built-in icon on
the dashboard and the sign-in page.

## Welcome text

Put `branding/welcome.md` (Markdown). It replaces the "Getting started" message on the dashboard, e.g. lab times,
rules, news, a link to the university's research computing policy:

```markdown
**Welcome!** The research computer is open to all students of the Faculty of Science.

* Lab sessions STA2101: Tuesdays 14:00-16:00, please start sessions with 1 core and 2 GB.
* Maintenance: first Saturday of the month, 08:00-10:00.
* [Research computing policy](https://umu.ac.ug/ict/research-computing)
```

## Limits and time

See [ADMIN-GUIDE.md → Fair sharing and limits](ADMIN-GUIDE.md#fair-sharing-and-limits). The forms in the portal
read the same settings, so the numbers people see always match what the scheduler enforces.

## Software on the compute node

People can install Python and R packages for themselves. For software everyone needs there are, from easiest:

1. **The catalogue**: `./manage.sh software add qgis` (also octave, paraview, gnuplot), or `software link` for
   MATLAB, Stata and SPSS installed with your licence (ADMIN-GUIDE.md, "Software").
2. **Spack or your own build into `/software`** with a module file: no image rebuild, and every compute server sees
   it (ADMIN-GUIDE.md, "Software (modules)").
3. **Containers** people pull themselves, when containers are on.
4. **Your own node image** on top of the released one, for things that must be in the system itself:

```dockerfile
# Dockerfile.node (in the install folder)
FROM wamarobert/research-portal-node:1.3.0
RUN /opt/jupyter/bin/pip install --no-cache-dir geopandas plotly xgboost
RUN R -q -e 'install.packages(c("tidyverse", "lme4"), repos = "https://cloud.r-project.org", Ncpus = 4)'
RUN dnf -y install gdal-devel && dnf clean all
```

```bash
sudo docker build -f Dockerfile.node -t umu/research-portal-node:1.3.0 .
```

and in `.env`: `NODE_IMAGE=umu/research-portal-node` (the version is `PORTAL_VERSION`). Then
`sudo ./manage.sh restart`. Repeat the build after each update.

## Apps

The apps are standard Open OnDemand "batch connect" apps, in the server image under
`/var/www/ood/apps/sys/rp_jupyter`, `rp_rstudio`, `rp_vscode`, `rp_desktop` and `rp_libreoffice`; the catalogue
programs' tiles are in `/var/www/ood/apps/rp-catalog` (source: `images/rootfs/server/var/www/ood/apps/sys/`
in the repository). Each has:

| File | What it is |
|---|---|
| `manifest.yml` | Name, icon, description, category |
| `form.yml.erb` | The fields on the launch page (hours, cores, memory, GPUs) |
| `submit.yml.erb` | How the fields become Slurm options |
| `template/script.sh.erb` | What runs on the compute node |
| `view.html.erb` | The "Open …" button |

The **Desktop** app (`rp_desktop`) uses Open OnDemand's VNC template: TigerVNC and Xfce on the compute node,
shown in the browser by noVNC. Programs installed on the compute node appear in its Applications menu, which makes
it the easiest way to offer software with windows without writing an app. A program in `/software` with a
`.desktop` file in `/software/share/applications` appears in that menu.

To change an app or add your own, copy the folder, edit it, and mount
it into the portal in a `docker-compose.override.yml`:

```yaml
services:
  portal:
    volumes:
      - ./apps/my_app:/var/www/ood/apps/sys/my_app:ro
```

The software itself must be installed on the compute node (see above). The
[Open OnDemand documentation](https://osc.github.io/ood-documentation/latest/how-tos/app-development/interactive.html)
explains the app format. Changes to the dashboard layout go in
`/etc/ood/config/ondemand.d/*.yml` the same way (see the Open OnDemand configuration reference).

## The sign-in page

![The sign-in page](images/signin.png)

The left panel shows your logo, `INSTITUTION_NAME`, a headline, the apps people get and `SUPPORT_CONTACT`, on
`BRAND_COLOUR`. On phones it becomes a short header above the form.

* **A campus photo** instead of the plain colour: put `branding/login-background.jpg` (landscape, at least
  1600 × 1200 pixels, under 1 MB) and run `./manage.sh setup`. The photo is tinted with your brand colour so the
  white text stays readable. Use a photo the university owns or may publish.
* **Logo**: `branding/logo.png`, as above. A square or round logo looks best (it is shown at 46 × 46 pixels).
* **Wording**: the templates are in the server image under `/usr/share/rp/dex-web/templates/` (source:
  `images/rootfs/server/usr/share/rp/dex-web/`) and the look in `themes/campus/styles.campus.css`. Change them in
  your own build. Words like `__INSTITUTION__` and `__SUPPORT__` are filled in from `.env` by `rp setup`.
