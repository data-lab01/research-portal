# Research Computing Portal images (packaged by Robert Bakyayita, MIT License)
#   target "server": Open OnDemand portal + Slurm controller/accounting + administration tool + deployment kit
#   target "node":   Slurm compute node with JupyterLab, R, RStudio Server (x86_64) and VS Code (code-server)
ARG SLURM_VERSION=26.05.6

# ---------------------------------------------------------------- Slurm, built from the official source
FROM rockylinux/rockylinux:9 AS slurm-build
ARG SLURM_VERSION
RUN dnf -y install epel-release dnf-plugins-core && dnf config-manager --set-enabled crb \
 && dnf -y install rpm-build gcc make bzip2 patch perl perl-devel perl-ExtUtils-MakeMaker munge-devel pam-devel \
      readline-devel mariadb-devel autoconf automake systemd systemd-devel hwloc-devel lua-devel json-c-devel http-parser-devel libyaml-devel \
      jansson-devel libjwt-devel dbus-devel numactl-devel python3 lz4-devel zlib-devel man2html-core \
 && dnf clean all
SHELL ["/bin/bash", "-c"]
# patches/: small fixes for running Slurm in containers (see patches/README.md)
COPY patches/ /patches/
RUN curl -fsSLO https://download.schedmd.com/slurm/slurm-${SLURM_VERSION}.tar.bz2 \
 && tar xjf slurm-${SLURM_VERSION}.tar.bz2 \
 && for p in /patches/*.patch; do patch -d slurm-${SLURM_VERSION} -p1 < "$p"; done \
 && tar cjf slurm-${SLURM_VERSION}.tar.bz2 slurm-${SLURM_VERSION} \
 && set -o pipefail && rpmbuild -ta slurm-${SLURM_VERSION}.tar.bz2 --with mysql --with hwloc --with lua --with numa --without debug \
      2>&1 | tail -5 \
 && mkdir /rpms && cp /root/rpmbuild/RPMS/*/*.rpm /rpms/ && ls /rpms

# ---------------------------------------------------------------- shared base: Rocky Linux 9, Slurm, munge
FROM rockylinux/rockylinux:9 AS base
SHELL ["/bin/bash", "-c"]
# fixed IDs so every container agrees on file ownership
RUN groupadd -r -g 980 slurm && useradd -r -u 980 -g slurm -d /var/lib/slurm -s /sbin/nologin slurm \
 && groupadd -r -g 981 munge && useradd -r -u 981 -g munge -d /var/run/munge -s /sbin/nologin munge
RUN dnf -y install epel-release dnf-plugins-core && dnf config-manager --set-enabled crb \
 && dnf -y install munge openssh-server openssh-clients sudo procps-ng iproute hostname which less nano \
      python3 python3-bcrypt hwloc-libs lua json-c http-parser libyaml jansson libjwt numactl-libs lz4 \
      mariadb-connector-c diffutils rsync tar gzip bzip2 git findutils \
 && dnf clean all
COPY --from=slurm-build /rpms/ /tmp/rpms/
RUN cd /tmp/rpms && dnf -y install slurm-2*.rpm slurm-perlapi-*.rpm slurm-slurmctld-*.rpm slurm-slurmd-*.rpm \
      slurm-slurmdbd-*.rpm slurm-contribs-*.rpm \
 && dnf clean all && rm -rf /tmp/rpms \
 && mkdir -p /var/spool/slurmctld /var/spool/slurmd /var/log/slurm /etc/slurm \
 && chown slurm:slurm /var/spool/slurmctld /var/log/slurm
COPY rootfs/common/ /
RUN chmod 755 /usr/local/sbin/rp-*

# ---------------------------------------------------------------- tests for the administration tool
FROM base AS test
COPY rootfs/server/usr/local/bin/rp /usr/local/bin/rp
COPY rootfs/server/usr/local/sbin/rp-user-map rootfs/server/usr/local/sbin/rp-mail rootfs/server/usr/local/sbin/rp-register /usr/local/sbin/
COPY tests/ /tests/
RUN chmod 755 /usr/local/bin/rp /usr/local/sbin/rp-user-map /usr/local/sbin/rp-mail && mkdir -p /etc/rp \
 && python3 -m unittest discover -s /tests -v && touch /tests-passed

# ---------------------------------------------------------------- server: Open OnDemand + Slurm controller + tools
FROM base AS server
# the build stops here if the tests failed
COPY --from=test /tests-passed /usr/share/rp/tests-passed
RUN dnf -y install https://yum.osc.edu/ondemand/4.2/ondemand-release-web-4.2-1.el9.noarch.rpm \
 && curl -fsSL -o /etc/pki/rpm-gpg/RPM-GPG-KEY-ondemand-SHA512 https://yum.osc.edu/ondemand/RPM-GPG-KEY-ondemand-SHA512 \
 && sed -i "s#^gpgkey=.*#gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-ondemand file:///etc/pki/rpm-gpg/RPM-GPG-KEY-ondemand-SHA512#" \
      /etc/yum.repos.d/ondemand-web.repo \
 && dnf -y module enable ruby:3.3 nodejs:22 \
 && dnf -y install ondemand mod_auth_openidc mod_ssl openssl mariadb rclone \
 && dnf clean all
# Dex's web pages, re-themed for the university (the controller writes the final copy into the sign-in service)
COPY --from=ghcr.io/dexidp/dex:v2.45.1 /srv/dex/web/ /usr/share/rp/dex-web/
COPY rootfs/server/ /
RUN chmod 755 /usr/local/sbin/rp-* /usr/local/bin/rp /var/www/ood/apps/sys/rp_*/template/*.sh.erb \
 && rm -rf /etc/httpd/conf.d/ssl.conf /etc/httpd/conf.d/welcome.conf /var/www/ood/apps/sys/bc_desktop \
 && mkdir -p /etc/ood/config/clusters.d /etc/ood/config/ondemand.d /etc/rp /var/lib/rp \
 && groupadd -r -g 982 rpreg && useradd -r -u 982 -g rpreg -d /nonexistent -M -s /sbin/nologin rpreg \
 && for f in passwd group shadow; do cp -p /etc/$f /etc/$f.base; done
# the deployment kit (docker-compose.yml, install.sh, manage.sh, docs ...): see get-kit
COPY kit/ /opt/research-portal/kit/
COPY get-kit /usr/local/bin/get-kit
RUN chmod 755 /usr/local/bin/get-kit
LABEL org.opencontainers.image.title="Research Computing Portal" \
      org.opencontainers.image.description="Open OnDemand + Slurm research computing portal for universities" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.source="https://github.com/data-lab01/research-portal" \
      org.opencontainers.image.authors="Robert Bakyayita"
ENTRYPOINT ["/usr/local/sbin/rp-entrypoint"]
CMD ["portal"]

# ---------------------------------------------------------------- node: Slurm compute node with the analysis software
FROM base AS node
ARG TARGETARCH
ARG CODE_SERVER_VERSION=4.146.0
ARG RSTUDIO_VERSION=2026.11.1-204
RUN dnf -y install R-core R-core-devel gcc gcc-c++ gcc-gfortran make cmake python3.12 python3.12-devel \
      openblas-devel libcurl-devel openssl-devel libxml2-devel zeromq-devel nmap-ncat lsof git-lfs \
      texlive-scheme-basic pandoc vim-enhanced htop tmux \
 && dnf clean all
# JupyterLab and the common Python data science packages, in one shared environment
RUN python3.12 -m venv /opt/jupyter \
 && /opt/jupyter/bin/pip install --no-cache-dir --upgrade pip \
 && /opt/jupyter/bin/pip install --no-cache-dir jupyterlab notebook ipywidgets pandas numpy scipy scikit-learn \
      matplotlib seaborn statsmodels sympy openpyxl pyarrow \
 && /opt/jupyter/bin/python -m ipykernel install --name python3 --display-name "Python 3" --prefix /opt/jupyter \
 && /opt/jupyter/bin/jupyter labextension disable --level=sys_prefix "@jupyterlab/apputils-extension:announcements"
# the R kernel for Jupyter
RUN R -q -e 'install.packages(c("IRkernel","rmarkdown","knitr"), repos="https://cloud.r-project.org", Ncpus=4)' \
 && PATH=/opt/jupyter/bin:$PATH R -q -e 'IRkernel::installspec(user=FALSE, prefix="/opt/jupyter")' \
 && rm -rf /tmp/Rtmp*
# Jupyter AI (chat panel and %%ai), connected to the university's own Campus AI server when CAMPUS_AI_URL is set
RUN /opt/jupyter/bin/pip install --no-cache-dir "jupyter-ai[jupyternaut,magics]==3.2.0"
# software modules (Lmod: "module avail", "module load") and containers (Apptainer, unprivileged: user namespaces,
# no setuid). FUSE is not available inside Docker: without the FUSE helpers Apptainer unpacks .sif images into a
# temporary folder (in /scratch) instead of mounting them.
RUN dnf -y install Lmod apptainer rclone && dnf clean all \
 && rm -f /usr/libexec/apptainer/bin/squashfuse_ll /usr/libexec/apptainer/bin/fuse2fs /usr/libexec/apptainer/bin/gocryptfs \
 && printf '%s\n' 'bind path = /projects' 'bind path = /scratch' >> /etc/apptainer/apptainer.conf \
 && mkdir -p /opt/rp/modulefiles/R && rv=$(R --version | awk 'NR==1 {print $3}') \
 && printf '%s\n' "help([[R $rv, the system R (also in RStudio and the R kernel in JupyterLab).]])" \
      "whatis(\"R $rv (always available; no need to load)\")" > "/opt/rp/modulefiles/R/$rv.lua"
# VS Code in the browser
RUN arch=$([ "$TARGETARCH" = arm64 ] && echo arm64 || echo amd64) \
 && dnf -y install https://github.com/coder/code-server/releases/download/v${CODE_SERVER_VERSION}/code-server-${CODE_SERVER_VERSION}-${arch}.rpm \
 && dnf clean all
# RStudio Server: only published for x86_64 on RHEL 9. It refuses to start without R's documentation folder,
# which the container base image leaves out (packages are installed without docs).
RUN if [ "$TARGETARCH" = amd64 ]; then \
      dnf -y install https://download2.rstudio.org/server/rhel9/x86_64/rstudio-server-rhel-${RSTUDIO_VERSION}-x86_64.rpm \
      && dnf clean all && systemctl disable rstudio-server 2>/dev/null || true; \
      mkdir -p /usr/share/doc/R; \
    else echo "RStudio Server is not available for $TARGETARCH; skipped"; fi
# Linux desktop in the browser (Xfce through TigerVNC + noVNC) for point-and-click software
RUN dnf -y install xfce4-session xfce4-panel xfce4-terminal xfwm4 xfdesktop xfce4-settings Thunar mousepad \
      dbus-x11 tigervnc-server python3-websockify firefox liberation-fonts dejavu-sans-fonts xorg-x11-xauth \
      evince ristretto xfce4-screenshooter \
 && dnf clean all \
 && sed -i '/^\[Desktop Entry\]/a NoDisplay=true' /usr/share/applications/xfce4-mail-reader.desktop
# LibreOffice from libreoffice.org (Rocky's own build has no windows: it only converts files in the background)
ARG LIBREOFFICE_VERSION=26.8.3
RUN a=$([ "$TARGETARCH" = arm64 ] && echo aarch64 || echo x86-64) && d=$([ "$TARGETARCH" = arm64 ] && echo aarch64 || echo x86_64) \
 && curl -fsSL "https://download.documentfoundation.org/libreoffice/stable/${LIBREOFFICE_VERSION}/rpm/${d}/LibreOffice_${LIBREOFFICE_VERSION}_Linux_${a}_rpm.tar.gz" \
      | tar -xz -C /tmp \
 && dnf -y install $(find /tmp/LibreOffice_*/RPMS -name "*.rpm") && dnf clean all && rm -rf /tmp/LibreOffice_* \
 && ln -sf /opt/libreoffice${LIBREOFFICE_VERSION%.*}/program/soffice /usr/local/bin/libreoffice
# figures for papers (Inkscape, GIMP). Bigger scientific programs (QGIS, Octave, ParaView ...) are not in the image:
# the ICT team adds them when needed into /software (./manage.sh software add qgis; see rp-app)
RUN dnf -y install inkscape gimp && dnf clean all
# people install extra packages for themselves: "pip install --user ..." in the shared Python environment, and
# install.packages() in R goes to a personal library in the home folder without asking
RUN sed -i 's/^include-system-site-packages = false/include-system-site-packages = true/' /opt/jupyter/pyvenv.cfg \
 && printf '%s\n' 'options(repos = c(CRAN = "https://cloud.r-project.org"))' \
      'local({ d <- Sys.getenv("R_LIBS_USER"); if (nzchar(d) && !dir.exists(d)) { dir.create(d, recursive = TRUE, showWarnings = FALSE); .libPaths(c(d, .libPaths())) } })' \
      >> /usr/lib64/R/etc/Rprofile.site
COPY rootfs/node/ /
RUN chmod 755 /usr/local/sbin/rp-* /usr/local/bin/vncserver /usr/local/bin/apptainer /usr/local/bin/rp-connect-drive && rm -f /etc/ssh/ssh_host_* \
 && ln -sf /usr/local/bin/apptainer /usr/local/bin/singularity \
 && for f in passwd group shadow; do cp -p /etc/$f /etc/$f.base; done
LABEL org.opencontainers.image.title="Research Computing Portal compute node" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.source="https://github.com/data-lab01/research-portal" \
      org.opencontainers.image.authors="Robert Bakyayita"
ENTRYPOINT ["/usr/local/sbin/rp-entrypoint"]
CMD ["node"]
