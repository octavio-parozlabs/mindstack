# Layout estable

Nada se mueve si la persona no lo movió. Abrir, elegir, escribir, cargar y mostrar errores cambian **contenido**, no **lugares**.

## Índice

- [Contenedores](#contenedores)
- [Sin scroll](#sin-scroll)
- [Lo que cambia adentro](#lo-que-cambia-adentro)
- [Lo que aparece](#lo-que-aparece)
- [Movimiento](#movimiento)
- [Cómo se verifica](#cómo-se-verifica)

## Contenedores

Un Dialog, un Sheet o un Drawer tiene el tamaño de su estado más grande, decidido al diseñarlo.

```mermaid
flowchart TB
    subgraph M["Dialog: ancho de un tamaño fijo (chico, mediano, grande), alto con tope"]
        H["título: siempre en el mismo lugar"]
        B["contenido: entra sin scroll (ver Sin scroll)"]
        F["botones: siempre en el mismo lugar"]
    end
    H --> B --> F
```

| Situación | Criterio |
|---|---|
| Ancho | uno de pocos tamaños fijos; nunca "lo que mida el contenido" |
| Alto | con tope; el contenido entra (ver [Sin scroll](#sin-scroll)) y, si como último recurso scrollea, título y botones quedan |
| Tabs o pasos | el contenedor mide lo que la Tab más grande; cambiar de Tab no cambia el tamaño |
| Una opción que muestra campos extra | el lugar de esos campos existe desde el principio |
| Contenido de largo desconocido | área de tamaño fijo con scroll; el contenedor no crece |
| Scroll de adentro | no se pasa a la página de atrás al llegar al final |

## Sin scroll

Las palabras en mayúsculas tienen el sentido del RFC 2119 (`architecture` §5 lo explica). Lo que queda debajo del borde no existe para quien no sabe que está ahí: un campo obligatorio escondido, un botón que hay que buscar. Un Dialog, un Sheet, un formulario o una pantalla DEBE entrar sin scroll en los viewports de referencia: **1280×720** en escritorio y **375×667** en móvil. Si no entra, se baja por esta escalera y se para en el primer escalón que alcance:

```mermaid
flowchart TD
    C[el contenido no entra en 1280×720 o en 375×667] --> A["1. recortar o agrupar:<br/>lo opcional colapsado, campos en columnas, textos más cortos"]
    A -- "sigue sin entrar" --> B["2. dividir:<br/>pasos o Tabs, cada uno entra solo<br/>(el contenedor mide lo que el más grande)"]
    B -- "sigue sin entrar" --> D["3. cambiar de contenedor:<br/>Dialog → Sheet → página propia"]
    D -- "sigue sin entrar" --> E["4. último recurso: scroll interno,<br/>título y botones fijos,<br/>anotado en Decisiones del SPEC con el motivo"]
```

- Excepción: una lista de largo desconocido (resultados, historial, logs) PUEDE scrollear adentro de su área de tamaño fijo. Es el dato el que crece, no el formulario.
- El escalón 4 NO DEBE usarse sin la decisión anotada: un scroll sin motivo escrito es hallazgo de revisión.
- El scroll horizontal NO DEBE aparecer nunca, salvo en una tabla ancha, dentro de su área (`accessibility.md`).

## Lo que cambia adentro

| Lo que cambia | Criterio |
|---|---|
| Error de un Field | su renglón está reservado; aparecer el texto no corre los campos de abajo |
| Botón que pasa a enviando | mismo tamaño; el Spinner entra sin empujar el texto ni agrandar el botón |
| Texto que alterna ("Mostrar" / "Ocultar") | el espacio es el del más largo |
| Números que cambian (contador, precio, reloj) | los dígitos tienen todos el mismo ancho |
| Ítem activo o en hover | se marca sin cambiar su tamaño |
| Datos que cargan | el Skeleton tiene la forma y el tamaño del contenido final |
| Imágenes y videos | su lugar tiene las medidas desde antes de que carguen |
| Texto corto, normal y muy largo | se recorta o hace salto de línea; nunca ensancha el contenedor ni lo desborda |
| Barra de scroll que aparece o desaparece | no corre el contenido |

## Lo que aparece

- toast, DropdownMenu, Tooltip, Popover y Dialog flotan encima: no ocupan lugar.
- Nada aparece **arriba** de lo que la persona está leyendo o por tocar. Lo que carga más, se agrega abajo.
- Un Alert que puede estar o no (aviso del sistema) tiene su lugar desde el primer momento, o flota.

## Movimiento

- Lo que se anima se desplaza o aparece; no cambia el tamaño de lo que tiene alrededor.
- Excepción: lo que la persona expandió a propósito (Accordion, Collapsible) corre lo de abajo, porque lo pidió.
- Toda animación se puede interrumpir, y si se interrumpe deja el estado final correcto.
- Con movimiento reducido activado en el sistema, nada se desplaza ni hace zoom; como mucho un fundido corto.

## Cómo se verifica

La métrica de layout shift (CLS) no alcanza: ignora lo que se mueve en el medio segundo después de un clic, que es justo "toqué una opción y el modal cambió". Se compara la posición de lo que tiene que quedarse quieto:

```ts
// Playwright: los botones del modal no se mueven al cambiar de pestaña ni al mostrar errores
const acciones = page.getByRole('dialog').getByRole('button', { name: 'Guardar' });
const antes = await acciones.boundingBox();
await page.getByRole('tab', { name: 'Avanzado' }).click();
await acciones.click(); // con errores de validación
expect(await acciones.boundingBox()).toEqual(antes);
```

Sin scroll: abrir cada Dialog, Sheet y pantalla del cambio a 1280×720 y a 375×667 y comprobar que no aparece barra de scroll, salvo la de una lista de largo desconocido o un escalón 4 anotado en el SPEC.

```ts
// Playwright: el Dialog entra sin scroll en los dos viewports de referencia
for (const size of [{ width: 1280, height: 720 }, { width: 375, height: 667 }]) {
  await page.setViewportSize(size);
  await page.getByRole('button', { name: 'Nuevo pedido' }).click();
  const dialog = page.getByRole('dialog');
  expect(await dialog.evaluate((el) => [...el.querySelectorAll('*')].some((n) => n.scrollHeight > n.clientHeight + 1 && getComputedStyle(n).overflowY !== 'visible'))).toBe(false);
  await page.keyboard.press('Escape');
}
```

Qué fijar por pantalla: título y botones de los Dialog y Sheet, botones de acción, el campo con foco, la primera fila visible de una lista.
