#!/usr/bin/env bash
# Hook Stop global. El orquestador termina el turno solo en dos salidas:
#   - las tareas de la cola (mindstack-cola) en todolist/4-done/ y el PR, fuera de draft, con CI verde (listo para mergear)
#   - una tarea en todolist/blocked/<slug>/ con BLOCKED.md (necesita a la persona)
# Una hija de cola ("/mindstack:orchestrate hija <slug>") termina antes: su tarea en 4-done con commit local, sin push.
# Solo actúa si orchestrate-start.sh dejó el marcador de ESTA sesión en el git dir del worktree.
# Exit 2 no deja parar y el stderr vuelve al modelo como lo que le falta. Exit 0 deja parar.
set -u

input=$(cat)
if command -v jq >/dev/null 2>&1; then
  session=$(jq -r '.session_id // empty' <<<"$input")
else
  session=$(grep -o '"session_id"[[:space:]]*:[[:space:]]*"[^"]*"' <<<"$input" | head -1 | sed 's/.*:[[:space:]]*"//; s/"$//')
fi
id=$(tr -cd 'A-Za-z0-9_-' <<<"$session")
[ -n "$id" ] || exit 0
gitdir=$(git rev-parse --git-dir 2>/dev/null) || exit 0
marker="$gitdir/mindstack-orchestrating/$id"
[ -f "$marker" ] || exit 0
root=$(git rev-parse --show-toplevel)
cola="$gitdir/mindstack-cola"

# Hija interactiva en un panel de tmux (orchestrate.md › Cola): no se cierra sola. Al parar, avisa al padre
# por su canal y cierra su panel (kill-window mataría también al padre, que está en la misma ventana). El cierre va en el servidor de tmux para que el hook termine antes.
fin_hija() {
  [ -n "${MINDSTACK_CANAL:-}" ] && [ -n "${TMUX_PANE:-}" ] || return 0
  tmux wait-for -S "$MINDSTACK_CANAL"
  tmux run-shell -b "sleep 1; tmux kill-pane -t '$TMUX_PANE'"
}

# No deja parar y le dice al modelo qué falta. Cuenta los rebotes seguidos sin avance (mismo HEAD, mismo
# git status, mismo motivo): a los rebotes_exige_blocked le exige blocked/; a los rebotes_deja_parar deja parar
# para no quemar tokens en un loop (config/defaults.conf, o .claude/mindstack.conf del proyecto).
rebote() {
  local f n=0 prev= exige parar
  # ponytail: sin config (plugin roto) el hook deja parar antes que trabar la sesión.
  exige=$("$(dirname "$0")/../scripts/config.sh" rebotes_exige_blocked); parar=$("$(dirname "$0")/../scripts/config.sh" rebotes_deja_parar)
  [ -n "$exige" ] && [ -n "$parar" ] || exit 0
  f=$( { git rev-parse HEAD; git status --porcelain; echo "$1"; } 2>/dev/null | cksum | cut -d' ' -f1)
  { read -r n prev <"$marker.rebotes"; } 2>/dev/null
  if [ "$prev" = "$f" ]; then n=$((n + 1)); else n=1; fi
  echo "$n $f" >"$marker.rebotes"
  if [ "$n" -ge "$parar" ]; then
    echo "mindstack: $n intentos de parar sin avance; se deja parar. Quedó: $1" >&2
    rm -f "$marker" "$marker.rebotes"; fin_hija; exit 0
  fi
  if [ "$n" -ge "$exige" ]; then
    echo "mindstack: $n intentos de parar sin avance. Pasá la tarea a blocked/ con BLOCKED.md, motivo: no avanza ($1). orchestrate.md › Bloquear." >&2
  else
    echo "mindstack: $1" >&2
  fi
  exit 2
}

# Agentes en segundo plano sin terminar: deja parar sin contar rebote; su aviso despierta la sesión.
# Se lee del transcript: lanzado = toolUseResult async_launched; terminado = <task-id> en un task-notification.
# Un Bash en segundo plano no cuenta: muere con la sesión sin dejar rastro (orchestrate.md › Un comando propio).
# El padre de una cola espera a sus hijas por su marcador, más abajo.
# ponytail: depende del formato del transcript de Claude Code; si cambia, vuelve a rebotar (el tope de rebotes corta).
transcript=$(grep -o '"transcript_path"[[:space:]]*:[[:space:]]*"[^"]*"' <<<"$input" | head -1 | sed 's/.*:[[:space:]]*"//; s/"$//')
if [ -f "$transcript" ]; then
  lanzados=$(grep -oE '"status":"async_launched","agentId":"[A-Za-z0-9]+"' "$transcript" | grep -oE '[A-Za-z0-9]+"$' | tr -d '"' | sort -u)
  for a in $lanzados; do grep -q "<task-id>$a</task-id>" "$transcript" || exit 0; done
fi

# Hija de una cola: termina con su tarea en 4-done (commit local) o en blocked/. El push y el PR son del padre.
hija=$(sed -nE 's/.*orchestrate[[:space:]]+hija[[:space:]]+([^[:space:]]+).*/\1/p' "$marker" | head -1)
if [ -n "$hija" ]; then
  if [ -d "$root/todolist/4-done/$hija" ] || [ -f "$root/todolist/blocked/$hija/BLOCKED.md" ]; then rm -f "$marker" "$marker.rebotes"; fin_hija; exit 0; fi
  rebote "'$hija' termina en 4-done con commit local, sin push, o en blocked/ con BLOCKED.md (orchestrate.md › Cola)."
fi

salir() { rm -f "$marker" "$marker.rebotes" "$cola"; exit 0; }

# Salidas antes de elegir tareas (orchestrate.md › diagrama): en la rama default, o sin cola escrita
# (no hay tarea, falta el plan). El orquestador escribe la cola apenas sabe qué corre en este turno.
default=$(git symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null | sed 's#^origin/##')
[ "$(git branch --show-current)" = "${default:-main}" ] && salir
[ -f "$cola" ] || salir

# Padre esperando a una hija: deja parar. El fin del proceso en segundo plano lo despierta.
# ponytail: una hija muerta sin limpiar deja su marcador; el padre lo borra al despertar (orchestrate.md › Cola).
for m in "$gitdir"/mindstack-orchestrating/*; do
  [ "$m" != "$marker" ] && [ "${m%.rebotes}" = "$m" ] && grep -Eqs 'orchestrate[[:space:]]+hija' "$m" && exit 0
done

# Las tareas de este turno son las de la cola. Una en 0-draft (Retomar la reabrió) también es salida: sigue /draft.
bloqueadas= abiertas= hechas=
while read -r s; do
  [ -n "$s" ] || continue
  if [ -f "$root/todolist/blocked/$s/BLOCKED.md" ]; then bloqueadas+="$s "
  elif [ -d "$root/todolist/4-done/$s" ]; then hechas+="$s "
  elif [ -d "$root/todolist/0-draft/$s" ]; then salir
  else
    e=sin-carpeta; for d in 1-pending 2-in-progress 3-in-review; do [ -d "$root/todolist/$d/$s" ] && e=$d; done
    abiertas+="$s($e) "
  fi
done <"$cola"

# Una bloqueada frena la cola. Lo ya terminado se sube como PR draft antes de parar (orchestrate.md › Cola).
# La cola queda escrita: Retomar la necesita.
if [ -n "$bloqueadas" ]; then
  if [ -n "$hechas" ] && command -v gh >/dev/null 2>&1 && ! gh pr view >/dev/null 2>&1; then
    rebote "bloqueada: $bloqueadas. Antes de parar, subí lo terminado ($hechas): push y gh pr create --draft (orchestrate.md › Cola)."
  fi
  rm -f "$marker" "$marker.rebotes"; exit 0
fi
if [ -n "$abiertas" ]; then
  rebote "tareas sin terminar: $abiertas. El turno termina en 4-done con CI verde o en blocked/ con BLOCKED.md (orchestrate.md › Un solo turno)."
fi

# ponytail: sin gh no se puede mirar el CI; se deja parar antes que trabar la sesión.
command -v gh >/dev/null 2>&1 || salir
if ! gh pr view >/dev/null 2>&1; then
  rebote "las tareas están en 4-done pero la rama no tiene PR. Seguí la fase pr (pr.md)."
fi
[ "$(gh pr view --json isDraft -q .isDraft 2>/dev/null)" = true ] && rebote "el PR sigue en draft: gh pr ready (pr.md)."
out=$(gh pr checks 2>&1); rc=$?
if [ "$rc" -eq 0 ] || grep -qi 'no checks reported' <<<"$out"; then salir; fi
[ "$rc" -eq 8 ] && rebote "CI pendiente. Esperá con 'gh pr checks --watch' y seguí pr.md."
rebote "CI rojo. Seguí pr.md: developer ci → qa → push, o blocked/ si es ajeno o la última ronda (rondas_ci)."
