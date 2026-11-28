# Generador de Asignaciones

Aplicación de escritorio para preparar el programa mensual de una congregación desde una laptop Windows. Propone un reparto a partir del padrón, las capacitaciones y las ausencias. La persona responsable revisa el borrador, publica la versión que quiere compartir y usa esa misma versión para exportar el programa y preparar recordatorios.

**Windows x64 · Python 3.12 · OR-Tools CP-SAT · SQLite**

[Instalación y uso](v2/README.md) · [Requisitos y criterios de aceptación](docs/requirements.md) · [Notas de V2.0.0](docs/releases/2.0.0.md)

## El problema

Un mes ordinario tiene entre **40 y 50 plazas personales**. Una ausencia puede dejar sin candidatos un puesto. Una reunión cancelada cambia la cobertura y, si se cancela toda la semana, la rotación de grupos debe quedar en pausa. Al mismo tiempo, quien prepara el mes necesita corregir una asignación, conservar otras y volver a exportar el programa que efectivamente publicó.

La V1 asignaba plazas conforme recorría el calendario. El caso que justificó cambiar el motor fue pequeño. Si una persona puede hacer **Audio o Video** y otra solo **Audio**, elegir primero a la persona más versátil para Audio deja Video vacante. En ese ensayo con datos ficticios, la heurística cubrió **1 de 2** plazas y CP-SAT cubrió **2 de 2** con las mismas restricciones efectivas. [Prueba de concepto y comparación con V1](spikes/assignment_solver/RESULTADOS.md)

## Decisiones de diseño

| Decisión                                                         | Por qué se tomó                                                                                                                                                                                                                                                  | Compromiso                                                                                                                                                                                                                                     |
| ---------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Resolver el mes completo con CP-SAT**                          | La disponibilidad de una persona afecta varias plazas y semanas. El modelo evalúa esas decisiones juntas y el dominio valida el resultado antes de guardarlo.                                                                                                    | La búsqueda tiene un presupuesto. La interfaz distingue un óptimo demostrado de un plan factible y avisa cuando la búsqueda termina sin una propuesta. [Optimizador](v2/src/generador_asignaciones_v2/optimizador.py)                          |
| **Priorizar la variedad después de la cobertura y los dobletes** | Un programa puede repartir bien la carga total y aun así asignar repetidamente el mismo puesto a la misma persona. Al revisar los repartos, se dio prioridad a variar el puesto y se mantuvo la carga como desempate.                                            | Una repetición sigue siendo válida cuando la cobertura o las capacitaciones la hacen necesaria. [Prioridades y aceptación de RF-05](docs/requirements.md#rf-05--optimización-y-diagnóstico)                                                    |
| **Editar un borrador y publicar versiones**                      | La persona responsable conserva el control sobre el programa. Puede bloquear asignaciones y regenerar una semana, un puesto o todo el mes. Al publicar, se captura el calendario y las asignaciones para que los archivos y la ronda correspondan a esa versión. | Publicar es una acción explícita. Los borradores pueden contener vacantes, y publicarlos con vacantes requiere confirmación. [Flujo mensual en la aplicación](v2/README.md#preparar-un-programa-mensual)                                       |
| **Mantener la aplicación y los datos en Windows**                | Una sola persona prepara el mes en su laptop. NiceGUI con pywebview permitió validar una matriz editable y un acceso directo. SQLite y Alembic permiten guardar cambios relacionados y migrar el esquema con respaldo previo.                                    | El despliegue depende del entorno de Windows. Los datos, respaldos y exportaciones se guardan en el perfil local. [Ensayo de escritorio](spikes/nicegui_desktop/RESULTADOS.md) · [Respaldo y recuperación](v2/README.md#base-local-y-respaldo) |
| **Conservar el Excel y reutilizarlo para imprimir**              | Las hojas «Programa General» y «Audio y Video» ya tenían un diseño de uso habitual. LibreOffice Calc convierte una copia local a PDF y las imágenes salen de sus páginas.                                                                                        | PDF y PNG requieren LibreOffice Calc. La copia de impresión ajusta «Audio y Video» a una página para mostrar todas las semanas. [Fidelidad de exportación](docs/requirements.md#rf-11--fidelidad-de-excel-pdf-y-png)                           |
| **Abrir WhatsApp y pedir una confirmación humana**               | La app agrupa los puestos de la semana en un mensaje por persona. El usuario revisa y envía el mensaje en WhatsApp, y después confirma el envío en la app.                                                                                                       | El registro refleja la confirmación del usuario. Al republicar, se conservan los envíos confirmados por semana y persona. [Flujo de WhatsApp](v2/README.md#recordatorios-de-whatsapp)                                                          |

### Cómo se decide un reparto

El optimizador aplica las restricciones obligatorias de calendario, capacitación y disponibilidad, incluidos los bloqueos válidos. Luego resuelve los objetivos en orden. Cada vez que demuestra el óptimo de una etapa, fija ese valor antes de pasar a la siguiente. Así, una mejora de descanso o variedad jamás cuesta una plaza cubierta.

```text
Cobertura → menos dobletes → variedad de puestos → carga del mes
          → equidad histórica → descanso → rotación de parejas y puestos
```

La prueba inicial también mostró el coste de este enfoque. En cuatro escenarios sintéticos se demostró el óptimo de cobertura y dobletes, mientras que la última etapa de rotación alcanzó su límite de tiempo con planes factibles. En el caso difícil quedaron **38 de 39 plazas cubiertas**. La vacante era Video y la única persona capacitada estaba ausente. Son resultados del prototipo y de esos escenarios. [Mediciones y límites de la prueba](spikes/assignment_solver/RESULTADOS.md#rendimiento)

## Arquitectura

Monolito modular en Python. La interfaz pide acciones y muestra resultados. El dominio contiene las reglas que comparten el editor y el optimizador. Los modelos de OR-Tools y SQLite viven en sus propios módulos.

```mermaid
flowchart LR
    UI["Ventana Windows"] --> B["Borrador editable"]
    B -->|Generar| CP["OR-Tools CP-SAT"]
    CP -->|Propuesta| R["Reglas del dominio"]
    R -->|Borrador validado| B
    B -->|Publicar| P["Versión publicada en SQLite"]
    P --> E["Excel, PDF y PNG"]
    P --> W["Recordatorios de WhatsApp"]
    W --> C["Confirmación manual"]
    C --> S["Registro local de envíos"]
```

La publicación también fija el ciclo de limpieza y hospitalidad. Un mes nuevo propone el siguiente grupo de la última publicación anterior. Si ya existe un mes posterior publicado, las correcciones del anterior deben respetar su rotación. [Reglas de grupos y decisiones pendientes](docs/requirements.md#decisiones-de-producto)

## Qué se comprueba

| Riesgo                                                          | Evidencia                                                                                                                                                                                                          |
| --------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Perder cobertura al repartir el mes o incumplir una restricción | Pruebas de dobletes, ausencias, rotación, bloqueos y regeneración parcial. [Pruebas V2](v2/tests/)                                                                                                                 |
| Cambiar el formato del documento al sustituir el exportador     | Comparación del libro Excel y de ambas hojas renderizadas, con meses de cuatro y cinco semanas. Las pruebas visuales requieren LibreOffice. [Pruebas del flujo mensual](v2/tests/test_flujo_mensual.py)            |
| Perder datos o duplicar una confirmación                        | Pruebas de migración, transacciones, restauración y conservación del registro de WhatsApp al reabrir y republicar. [Persistencia](v2/tests/test_persistencia.py) · [Recordatorios](v2/tests/test_recordatorios.py) |

GitHub Actions ejecuta Pytest y Ruff en Windows. Las pruebas y los ejemplos del repositorio emplean datos ficticios. [Workflow de Windows](.github/workflows/v2.yml)

## Instalación y referencia

- **Usar la V2.** La guía cubre el ZIP de Windows, el inicio desde el repositorio, las exportaciones y la recuperación de respaldos. [Guía de V2](v2/README.md)
- **Consultar las versiones.** Las publicaciones y los paquetes adjuntos se encuentran en Releases. [Releases en GitHub](https://github.com/IsmaGarciaC/generador-asignaciones/releases)
- **Seguir el desarrollo.** El roadmap registra el alcance y la verificación de cada entrega. [Roadmap](docs/roadmap.md)
- **Consultar la V1.** La guía histórica describe la aplicación heredada y su papel como referencia para importación y formato Excel. [Documentación de V1](docs/v1.md)
