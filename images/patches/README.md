# Slurm patches

Applied to the official Slurm source before it is compiled (see `../Dockerfile`, stage `slurm-build`).

| Patch | Why |
|---|---|
| `slurm-env-clone-fallback.patch` | When a job asks for the user's login environment (Open OnDemand does this), `slurmd` runs `su - user` inside new PID and mount namespaces. Docker refuses to create namespaces in a normal (unprivileged) container, and Slurm then stops with `fatal: clone: Operation not permitted`. Slurm already falls back to a plain `fork` when namespaces are switched off on the host; the patch uses the same fallback when creating them is refused (`EPERM`). Nothing changes on hosts where namespaces work. |

When you move to a newer Slurm version, check that each patch still applies (the build stops if it does not)
and drop patches that upstream Slurm has made unnecessary.
