# Research Computing Portal: the same settings as batch jobs and sessions get (software modules, Campus AI),
# for terminals on the compute server. Written by rp setup from .env.
if [ -r /accounts/session-env ]; then
  while IFS='=' read -r _k _v; do
    case "$_k" in ''|\#*) continue ;; esac
    export "$_k=$_v"
  done < /accounts/session-env
  unset _k _v
fi
