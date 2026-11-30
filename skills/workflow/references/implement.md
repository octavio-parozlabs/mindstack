# Implementar: el loop

Lo corre el orquestador (fase implement) en un worktree. Requiere la carpeta en `todolist/1-pending/<slug>/`. Termina con todas las tareas tachadas en `TODO.md`, Done verde y la carpeta en `2-in-progress/`, y **el orquestador sigue en el mismo turno** con la fase review. No abre el PR.

```mermaid
sequenceDiagram
    participant O as orquestador (sesión principal)
    participant Q as qa (subagente)
    participant D as developer (subagente)
    participant A as analyst (subagente)
    O->>O: git mv a 2-in-progress, commit
    loop mientras TODO.md tenga una línea sin [x]
        O->>Q: testear slug n: tests de la tarea contra el SPEC, en rojo
        Q-->>O: TESTS ROJOS n (o TESTS OK n si la tarea es rol qa)
        opt rol: developer
            O->>D: implementar slug n: ponerlos en verde
            D-->>O: TASK OK n / DECISION / TEST / BLOCKED
            opt DECISION
                O->>A: consensus.md
                A-->>O: OPTION → Decisiones, se relanza n · sin evidencia → Bloquear
            end
        end
        O->>O: commit wip(slug): tarea n (local, sin push)
    end
    O->>O: Done entero, env-up
    O->>O: sigue con review.md, sin terminar el turno
```

## Dónde estás

```!
pwd
ls todolist/1-pending/ 2>/dev/null || true
```

Tu directorio y las tareas pendientes.

- Carpeta en `2-in-progress/` (se retomó de `blocked/`, o la sesión se cortó): seguí el loop desde la primera tarea sin tachar del `TODO.md`, sin los pasos 2 y 3 del Arranque.
- Carpeta en otro lado que no sea `1-pending/`: pará. El estado es la carpeta y solo el plan terminado la pone en pendiente.

## Arranque

1. Estás en la rama del PLAN (`rama:`); si no, pará y decilo. El flujo no crea ramas: la rama la abrió la persona (`claude -w`, orca o a mano).
2. `git mv todolist/1-pending/<slug> todolist/2-in-progress/<slug>`, commit propio `plan(<slug>): implement`.
3. Si hay `graphify-out/`: `/graphify . --update --no-viz`.
4. Si hay `docker-compose.yml` y `$CI` está vacío: `${CLAUDE_PLUGIN_ROOT}/scripts/env-up.sh <entorno> db` (`<entorno>` = nombre de la carpeta del checkout, `basename $(git rev-parse --show-toplevel)`: uno por rama, aunque lleve una cola). Levanta solo la DB de la tarea, aislada, con copia de la tuya (`skills/workflow/references/environment.md`). Sin compose, el stack dice cómo se corre; nada se levanta todavía.

## El loop

Lo hace la sesión principal, sin plugin de loop: lee `TODO.md`, lanza un subagente por tarea y vuelve a leer. Cada subagente arranca con contexto vacío, así que treinta tareas no ensucian a la que sigue; la sesión principal solo acumula la última línea de cada uno.

```
mientras TODO.md tenga una línea sin [x]:
  n = la primera sin [x], en orden
  Agent qa "testear <slug> <n>"            → tests de la tarea, nuevos o actualizados según el SPEC
      TESTS ROJOS n  → (rol developer) sigue abajo
      TESTS OK n     → (rol qa) tachada → commit
  Agent developer "implementar <slug> <n>" → los pone en verde sin tocarlos
      TASK OK n      → commit
      TEST: <archivo> <por qué> → Agent qa "testear <slug> <n>" con eso; qa lo corrige o lo confirma; relanzar n
      DECISION: ...  → consensus.md → la respuesta queda en Decisiones → relanzar n
      BLOCKED: ...   → orchestrate.md › Bloquear
  commit wip(<slug>): tarea n   (git add -A: código, tests, TODO, CHANGELOG; sin push)
  la misma n falla fallos_por_tarea veces → orchestrate.md › Bloquear
Done entero, en primer plano (orchestrate.md › Un comando propio); rojo → Agent developer "ci <slug> local" con el log → commit wip(<slug>): done local
```

**No se termina el turno entre tareas ni al final del loop.** Un resumen de "voy por la 3 de 8" no es una parada: la persona no lo pidió y frena todo. El turno termina solo en `4-done/` o en `blocked/` (`orchestrate.md › Un solo turno`).

Reglas dentro del loop:

| Regla | Por qué |
|---|---|
| Una tarea por subagente. Si no cierra en una, el developer la parte en `na` y `nb` en `TODO.md` y lo anota en Decisiones | el PLAN no se toca; el TODO sí |
| Primero los tests (`qa`), después el código (`developer`). El developer no toca tests: si uno contradice el SPEC, lo dice con `TEST:` | TDD: el test sale del SPEC, no de lo que el código terminó haciendo |
| Un test existente que el SPEC cambia lo actualiza `qa`, en el mismo paso, con fila en Decisiones citando el `CA-n` | un test que se ajusta al código no prueba nada; uno que se ajusta al SPEC sí |
| No bajar umbral de cobertura ni desactivar lint | el Done cambia debajo del loop |
| Sin refactors grandes. Lo que molesta y no es de la tarea va a Observaciones o a `TECHNICAL_DEBT.md` | un refactor es otra tarea con su SPEC |
| Un commit `wip(<slug>): tarea n` por tarea, local; el push es uno solo, en la fase pr (`git.md`) | el trabajo no se pierde con un crash o un `checkout`; CI corre una vez |

## Al terminar

- Done pasó entero: dejalo en la salida con comando y resultado.
- Si hay compose y `$CI` vacío: `env-up.sh <entorno>` levanta api y web de la rama en `localhost`, en los puertos de la tarea. Fila en `CHANGELOG › Cambios`: "entorno levantado: `http://localhost:52xx`". Sin compose: el comando del stack para levantar y la URL, en la misma fila. Es local; no se publica en ningún lado (`skills/workflow/references/environment.md`).
- La carpeta se queda en `2-in-progress/`. Una línea con Done verde y la URL donde probar, **y en el mismo turno** seguí con `review.md`. La persona prueba cuando quiere; no se la espera.

Lo que la persona pida después en la sesión ("el botón dice Guardar, no Enviar") se hace acá con las mismas reglas: tests de `qa` primero, después el developer, commit `wip`.
