---
title: "<título corto, en imperativo: Permitir reintentos en pagos fallidos>"
slug: <slug>
fecha: AAAA-MM-DD
camino: quick | full
prioridad:   # alta | media | baja; vacía = sin decidir. La pone la persona (escala: templates/IDEAS.md)
tags: []     # módulos o temas, en minúscula: [accesibilidad, checkout]. Reusá los que ya existen
padre:
---

# <mismo título>

<!-- Formato del SPEC. Cómo se escribe: references/analyze.md; cuándo se congela: SKILL.md › Qué se congela y qué se escribe. -->

## Pedido original

Lo que la persona dijo, textual. Dos o tres renglones. Acá no se interpreta: es la evidencia de qué se pidió.

## Cómo funciona hoy

Un diagrama del estado actual entre los actores que el cambio toca. Secuencia si es una interacción; flowchart si es una decisión; stateDiagram si es un ciclo de vida. Uno a tres renglones debajo diciendo qué duele. Un lector que solo mira el diagrama tiene que entender el problema.

```mermaid
sequenceDiagram
    participant W as web
    participant A as api
    participant P as pagos
    W->>A: POST /checkout
    A->>P: cobrar
    P-->>A: timeout
    A-->>W: 500 (hoy: el usuario no sabe si pagó)
```

## Qué se hace

Un párrafo. Qué cambia y para quién. Si no entra en un párrafo, son dos tareas.

Diagrama propuesto, del mismo tipo que el de arriba, para que se comparen a simple vista.

```mermaid
sequenceDiagram
    participant W as web
    participant A as api
    participant P as pagos
    W->>A: POST /checkout
    A->>P: cobrar (idempotency key)
    P-->>A: timeout
    A->>P: consultar estado
    P-->>A: cobrado
    A-->>W: 200 (propuesto: no reintenta, no duplica)
```

## UX/UI (solo si toca la interfaz)

Lo que el developer no puede adivinar mirando el código: qué ve la persona, qué dispara cada cosa y qué se queda quieto. Los criterios generales (contraste, modos claro y oscuro, layout estable, accesibilidad) están en la skill `mindstack:design`; acá va lo de esta pantalla. La propuesta inicial la escribe el agente `designer` en `notes/ux.md`; esta sección es esa propuesta corregida con la persona. Sin esta sección, el developer decide el diseño y QA no tiene contra qué comparar.

**Flujo de pantallas**: qué pantalla, modal o panel lleva a cuál, y con qué acción.

```mermaid
stateDiagram-v2
    [*] --> Pedido: /orders/:id
    Pedido --> ConfirmarReintento: clic "Reintentar pago"
    ConfirmarReintento --> Pedido: "Cancelar" o Escape
    ConfirmarReintento --> Procesando: "Confirmar"
    Procesando --> Pedido: cobrado (toast "Pago acreditado")
    Procesando --> ConfirmarReintento: rechazado (error en el modal, sin cerrarlo)
```

**Referencias de UI**: una `SCR-n` por pantalla, modal o panel del flujo, con su nodo del diagrama. Un estado que cambia la disposición (vacío, error, sin permiso) es su propio wireframe (`SCR-1b`); el que no, queda en la tabla de estados. La fuente es `wireframes/<nombre>.wireloom` ([Wireloom](https://github.com/StardockCorp/Wireloom)): qué hay, dónde y agrupado con qué, no con qué componente ni con qué CSS. Las `annotation` citan el `CA-n` o `CB-n` del elemento. El SVG lo genera `node ${CLAUDE_PLUGIN_ROOT}/scripts/wireframes.mjs <carpeta>/wireframes`; acá va solo el link, nunca el SVG pegado. El SVG es para la persona; los agentes leen la fuente.

### SCR-1: Pedido

Nodo: `Pedido` · Fuente: `wireframes/pedido.wireloom`

![Pedido](wireframes/rendered/pedido.svg)

### SCR-2: Confirmar reintento

Nodo: `ConfirmarReintento` · Fuente: `wireframes/confirmar-reintento.wireloom`

![Confirmar reintento](wireframes/rendered/confirmar-reintento.svg)

**Interacciones**: una fila por cosa que la persona hace o que le pasa.

| Cuando | Se muestra | Cómo | Dónde | Qué no se mueve |
|---|---|---|---|---|
| clic en "Reintentar pago" | confirmación con el monto | AlertDialog | centro | la página de fondo |
| "Confirmar" | spinner en el botón | el botón muestra que está cargando, mismo tamaño | pie del AlertDialog | título y botones del AlertDialog |
| el cobro falla | mensaje del proveedor | texto en el renglón reservado bajo el título | dentro del AlertDialog | botones del AlertDialog |
| el cobro pasa | "Pago acreditado" | toast, 5 s | abajo a la derecha | contenido de la página |

**Estados de cada pantalla**: qué se ve en cada uno; si alguno no aplica, se dice.

| Pantalla | Cargando | Vacío | Error | Sin permiso | Con datos |
|---|---|---|---|---|---|
| Pedido | skeleton con las medidas del detalle | — | mensaje + "Reintentar" | 403: "No tenés acceso a este pedido" | detalle + botón |

**Componentes y medidas**: modales y paneles con su tamaño (chico, mediano, grande), qué parte scrollea y qué queda fijo; qué contenido aparece o cambia y cómo reserva su lugar.

**Textos**: títulos, botones, mensajes de error y de éxito, textuales. Lo que la persona va a leer no lo inventa el developer.

**Responsive y accesibilidad propios de esta pantalla**: qué cambia en mobile, orden de foco, a dónde va el foco al abrir y cerrar, atajos. Si no hay nada fuera de lo de `mindstack:design`, se dice "lo de `mindstack:design`".

## Qué no se hace

Lo que alguien va a querer meter y no entra. Una línea cada uno, con el motivo si no es obvio.

- ...

## Supuestos

Lo que se asume y no se verificó. Si uno resulta falso durante la implementación, va a Decisiones del CHANGELOG; si invalida el alcance, es otra tarea.

- ASUMO que ...

## Diagnóstico (solo si es un fix)

Si la tarea arregla algo, antes de los casos borde va esto. Sin reproducción no se aprueba la tarea.

- **Síntoma**: qué se ve, dónde, desde cuándo. Textual, con el error exacto si lo hay.
- **Reproducción** (la escribe `qa` por encargo del analista, en caja negra, sin conocer la causa probable; ver `notes/repro.md`): nivel `unit` / `integration` / `e2e` / `manual`. La entrada mínima, el test o los pasos, y la salida observada frente a la esperada.
- **Causa probable**: `archivo:línea`, por qué, confianza en %. Es hipótesis del analista; la confirma o refuta el planificador en `PLAN.md › Acoplamiento`.
- **Descartado**: qué se miró y no es.

```mermaid
flowchart LR
    E[POST /checkout con timeout] --> H[pagos.service.ts:42 reintenta sin consultar estado] --> D[cobro duplicado]
```

## Casos borde

Uno por sección, numerados `CB-n`. El id es estable: QA lo busca en los tests y lo cita en `REVIEW-qa.md`. Cada uno con su diagrama: es lo que QA va a reproducir sin preguntarle al analista.

### CB-1: <qué pasa cuando ...>

Entrada o situación. Qué tiene que pasar. Qué no tiene que pasar.

```mermaid
flowchart LR
    E[entrada: timeout del proveedor] --> R{¿hubo cobro?}
    R -- no --> X[reintentar, máx 3]
    R -- sí --> OK[marcar pagado, no reintentar]
    R -- desconocido --> C[consultar estado antes de reintentar]
```

### CB-2: <...>

## Criterios de aceptación

Lo que tiene que ser cierto cuando está hecho. Una regla por línea, con id `CA-n`, verificable por un test con una entrada concreta, no por opinión. Entre paréntesis, los CB que cubre. `/mindstack:plan` copia cada `CA-n` a `CHECKLIST.md`, y el `verifier` no tacha ninguno sin código, test y evidencia: **lo que no está acá, nadie lo exige.**

Cada `CA-n` lleva una palabra en mayúsculas con el sentido del RFC 2119 (aclarado por el RFC 8174: solo en mayúsculas tienen este sentido):

| Palabra | Qué significa | Si no se cumple |
|---|---|---|
| **DEBE** / **NO DEBE** | obligatorio | no hay Done: se arregla o la tarea se bloquea |
| **DEBERÍA** / **NO DEBERÍA** | lo esperado, salvo un motivo | el `approver` PUEDE mandarlo a `TECHNICAL_DEBT.md` con motivo y vencimiento en vez de arreglarlo |
| **PUEDE** | opcional | no lleva `CA-n`: va en "Qué se hace" |

Si dudás entre DEBE y DEBERÍA, es DEBE.

Por cada endpoint (o comando, o evento) que se toca, una línea por regla: cada campo (tipo, rango, obligatorio, existe), quién puede llamarlo, y qué responde cuando falla.

- CA-1 `POST /orders` con `quantity` ≤ 0 o no entero DEBE responder 422 `VALIDATION_ERROR` con `errors[].pointer` `#/quantity`
- CA-2 `POST /orders` con `productId` que no existe DEBE responder 422 `VALIDATION_ERROR` con `errors[].pointer` `#/productId`
- CA-3 `POST /orders` sin `address` DEBE responder 422 `VALIDATION_ERROR` con `errors[].pointer` `#/address`
- CA-4 `POST /orders` sin sesión DEBE responder 401
- CA-5 con stock insuficiente DEBE responder 409 `OUT_OF_STOCK` y NO DEBE crear nada (CB-1)
- CA-6 el Dialog "Nuevo pedido" DEBERÍA entrar sin scroll en 375×667

## Dudas

Toda decisión que falta cerrar, numerada `D-n`. El número no se reusa ni se renumera. La persona contesta por número: `D-1 ok` (la ⭐), `D-2 b`, `D-3 ninguna: …`. Una duda cerrada se aplica en ese momento a la sección que cambia (CA, CB, UX, wireframe, Qué no se hace) y queda tachada acá con su destino; la ronda termina en commit. Si al pedir el plan queda alguna abierta, el plan la hereda como riesgo.

### D-1 · Reintento con la pestaña cerrada

- **Estado**: el pedido #1042 tiene el pago en "fallido". La persona aprieta "Reintentar pago", confirma y cierra la pestaña antes de que el proveedor responda (tarda hasta 30 s).
- **Pregunta**: ¿qué pasa con ese reintento?
- **Opciones**:
  - a) ⭐ Sigue en el servidor; al volver, el pedido muestra el resultado y un toast si cambió. Es como ya funcionan los cobros (`pagos.service.ts:42`).
  - b) Se cancela al cerrar la pestaña; el pago queda "fallido".
  - c) Sigue en el servidor y además manda un mail con el resultado.
- **Por qué ⭐**: no deja cobros a medias y no agrega mails que nadie pidió.

### ~~D-2 · Quién puede reintentar~~ → cerrada: a · CA-4, CB-2
