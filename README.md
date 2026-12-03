# CEmestre — Etapa 3: Paradigma Lógico

## 1. Descripción del proyecto

CEmestre es un sistema desarrollado de manera incremental durante el curso de Paradigmas de Programación. Su objetivo general es apoyar a un estudiante en la construcción de un horario de matrícula válido, utilizando un paradigma distinto en cada etapa. La tercera etapa corresponde al paradigma lógico y se desarrolla en **SWI-Prolog**.

La responsabilidad de esta etapa consiste en recibir las combinaciones de horario generadas por Racket y evaluarlas contra un conjunto configurable de reglas de política académica. Para cada combinación determina:

```text
¿Cumple todas las reglas?
        ↓
Si no cumple: ¿cuál es la primera regla que viola?
```

Prolog no genera combinaciones, no agrega ni elimina cursos, no cambia grupos y no recalcula choques, requisitos, correquisitos ni créditos. Esas responsabilidades pertenecen a C y Racket. Su resultado es un archivo JSON con el veredicto de cada combinación, que consume la Etapa 4 (C#).

---

# 2. Arquitectura del proyecto

## 2.1 Lugar dentro de CEmestre

CEmestre está formado por programas independientes que se comunican únicamente mediante archivos:

```text
ETAPA 1 — C          catálogo, elegibilidad y choques
      ↓  catálogo JSON 3.0
ETAPA 2 — RACKET     combinaciones de horario sin choques
      ↓  combinaciones JSON 3.0
ETAPA 3 — PROLOG     evaluación de política académica
      ↓  evaluación JSON 1.0
ETAPA 4 — C#         exploración y visualización
```

Cada etapa agrega información o toma decisiones propias de su paradigma y no recalcula lo de las anteriores. Una ejecución trabaja sobre un único plan de estudios (Ingeniería en Computadores o Ingeniería Electrónica).

## 2.2 Flujo interno

```text
combinaciones.json            politica.pl
        │                          │
        ↓                          ↓
 combinations_loader         policy_loader
 (JSON → curso/5,            (lectura, validación
  combinacion/3)              y carga en módulo politica)
        │                          │
        └─────────┬────────────────┘
                  ↓
     validar_cobertura_carreras
                  ↓
     registrar_combinaciones   → hechos combinacion/3
                  ↓
     evaluar_todas (backtracking + findall)
                  │
        ┌─────────┼──────────┐
        ↓         ↓          ↓
    balance    límite     incompat.
    carrera     área
        └─────────┼──────────┘
                  ↓
         primera_violacion (corte)
                  ↓
           result_writer
                  ↓
   evaluacion_combinaciones.json  → C#
```

Los objetos JSON solo existen dentro del loader. Las reglas trabajan exclusivamente sobre términos lógicos, lo que mantiene separadas la representación externa y la lógica del dominio.

## 2.3 Organización del repositorio

```text
ParadogmasPL/
│
├── src/
│   ├── main.pl                      orquestación, CLI y errores
│   ├── io/
│   │   ├── combinations_loader.pl   JSON de Racket → términos
│   │   ├── policy_loader.pl         carga y validación de la política
│   │   └── result_writer.pl         resultados → JSON
│   ├── domain/
│   │   ├── evaluator.pl             primera violación y recorrido
│   │   └── combination_queries.pl   hechos combinacion/3 y consultas multimodo
│   └── rules/
│       ├── career_balance.pl        BALANCE_CARRERA
│       ├── area_limit.pl            LIMITE_AREA
│       └── incompatibility.pl       INCOMPATIBILIDAD
│
├── data/
│   ├── input/                       combinaciones de entrada
│   ├── policy/politica.pl           política oficial
│   └── output/                      resultados
│
├── tests/
│   ├── unit/                        pruebas por módulo
│   ├── integration/                 ejecutable y flujo con datos reales
│   └── fixtures/                    JSON y políticas de prueba
│
└── docs/contracts/                  contrato maestro y contratos por historia
```

## 2.4 Capas y dependencias

```text
main
 ├── io       (lectura, escritura, errores de frontera)
 ├── domain   (evaluador y consultas)
 └── rules    (una regla por módulo)
```

- Los módulos de `rules/` y `domain/` no realizan I/O, no imprimen y no terminan el programa.
- Las tres reglas son independientes y solo se combinan en `evaluator.pl`.
- `main.pl` es el único que convierte excepciones en mensajes y códigos de salida.

---

# 3. Plan, carrera y área

Esta distinción es fundamental para la etapa.

| Concepto | Qué representa | Dónde se usa |
|---|---|---|
| **Plan** | El plan que cursa el estudiante (IC o IE) | Selecciona el catálogo en C; Prolog no lo usa |
| **Carrera** | La escuela que imparte el curso (procedencia) | Regla de balance entre carreras |
| **Área** | Clasificación amplia definida por el equipo | Regla de límite de cursos por área |

Un mismo plan contiene cursos de muchas escuelas: el plan de Computadores incluye cursos de Matemática, Física, Química, etc. Por eso:

```text
carrera ≠ area
```

Ejemplos reales:

| Curso | Carrera | Área |
|---|---|---|
| CE1101 introducción a la programación | `computadores` | `computadores` |
| MA1403 matemática discreta | `matematica` | `matematicas` |
| FI1202 laboratorio física general II | `fisica` | `ciencias_naturales` |
| CI1407 habilidades de comunicación en ingeniería | `lenguaje` | `comunicacion` |
| CE5701 electiva I | `computadores` | `optativas` |
| SE1221 Fútbol I | `cultura_deporte` | `optativas` |

## 3.1 Tabla de procedencias

La carrera la resuelve C a partir del prefijo del código, con una única tabla central. Prolog la recibe ya resuelta y no repite esta lógica.

| Prefijo | Carrera | Prefijo | Carrera |
|---|---|---|---|
| CE | `computadores` | QU | `quimica` |
| CA | `computacion` | CI | `lenguaje` |
| EL | `electronica` | CS | `sociales` |
| MA | `matematica` | SE | `cultura_deporte` |
| FI | `fisica` | AE | `administracion` |
| MI | `electromecanica` | PI | `produccion_industrial` |
| SO | `seguridad_laboral` | CM | `materiales` |

## 3.2 Clasificación de áreas

```text
ciencias_naturales   matematicas   comunicacion
computadores         optativas     electronica
```

Las categorías son deliberadamente amplias. Categorías como `calculo` o `fisica_1` reducirían la utilidad de la regla de máximo por área. El área es un dato del catálogo: C no la deduce del prefijo, porque un curso `CE` puede ser `computadores` u `optativas`.

---

# 4. Estructuras de datos desarrolladas

## 4.1 `curso/5`

Representación canónica de una selección:

```prolog
curso(Codigo, Grupo, Creditos, Carrera, Area)
```

```prolog
curso('MA1403', 4, 4, matematica, matematicas)
```

`Codigo`, `Carrera` y `Area` son átomos. Los códigos van entre comillas simples porque empiezan con mayúscula.

## 4.2 `combinacion/3`

```prolog
combinacion(Id, Cursos, CreditosTotales)
```

```prolog
combinacion(1,
    [ curso('CE1101', 1, 3, computadores, computadores),
      curso('MA1403', 4, 4, matematica, matematicas) ],
    7)
```

`Id` es un identificador secuencial que asigna el loader según el orden del JSON. Solo sirve para trazabilidad durante la ejecución; no tiene significado académico.

## 4.3 Razones de rechazo

Las razones son términos estructurados, nunca textos libres:

```prolog
balance_carrera(Carrera)
limite_area(Area)
incompatibilidad(CursoA, CursoB)
```

## 4.4 Resultado de evaluación

```prolog
resultado(true, ninguna)       % cumple
resultado(false, Razon)        % rechazada
```

Internamente cada combinación evaluada se agrupa como `evaluado(Combinacion, Resultado)`.

## 4.5 Política

Los parámetros son hechos, cargados en el módulo `politica`:

```prolog
max_porcentaje_carrera(Carrera, Porcentaje).
max_cursos_area(N).
incompatible(CursoA, CursoB).
```

Las reglas los consultan con calificación explícita (`politica:max_cursos_area(N)`), así que no contienen ningún valor escrito en el código.

---

# 5. Decisiones de diseño

## 5.1 Frontera JSON → dominio lógico

El JSON se lee con `library(http/json)` como diccionarios de SWI-Prolog. Esos diccionarios se validan y se convierten de inmediato a `curso/5` y `combinacion/3` dentro de `combinations_loader.pl`. Ninguna regla conoce el formato JSON.

## 5.2 Validación de entrada

Antes de aplicar reglas se valida el contrato con Racket:

```text
schemaVersion   = "3.0"
curso           texto no vacío
grupo           entero positivo
creditos        entero no negativo
carrera, area   texto no vacío
creditosTotales entero no negativo
suma de créditos individuales = creditosTotales
```

La comprobación de la suma es de integridad del contrato, no un filtro académico. Una entrada con cero combinaciones es válida y produce una salida vacía.

## 5.3 Política leída sin `consult/1`

`politica.pl` se lee término por término con `read_term/3`. Así, una directiva como `:- initialization(...)` se lee como un término normal y se rechaza, en lugar de ejecutarse. La política se valida completa antes de cargarla; una política inválida no deja hechos parciales ni borra la anterior.

Validaciones:

- cada porcentaje es numérico y está entre 0 y 100;
- una carrera no tiene dos porcentajes distintos;
- existe exactamente un `max_cursos_area/1`, entero no negativo;
- ningún curso es incompatible consigo mismo y cada par se declara una sola vez;
- toda carrera presente en las combinaciones tiene porcentaje.

## 5.4 Hechos dinámicos solo para datos de entrada

`assertz/1` se usa únicamente para cargar la política y registrar las combinaciones de entrada (`registrar_combinaciones/1`). No se guardan con `assert/retract` resultados, contadores, violaciones ni estados intermedios: todo lo calculado viaja por argumentos, unificación, recursión y backtracking.

## 5.5 Comparación de porcentajes sin punto flotante

La regla de balance compara:

```text
creditosCarrera × 100  >  creditosTotales × porcentajeMaximo
```

Ejemplo: 4 créditos de 10 con máximo 50 → `400 > 500` es falso, cumple. Estar exactamente en el máximo es válido.

## 5.6 Orden determinista de las razones

Cuando varias carreras, áreas o pares violan la misma regla, cada regla los devuelve por backtracking en el orden en que aparecen en la combinación. El evaluador toma la primera solución, así que la misma entrada produce siempre la misma razón. En `incompatibilidad(A, B)`, `A` es el curso que aparece primero en la combinación.

---

# 6. Reglas de política académica

## 6.1 Regla 1 — Balance entre carreras (`BALANCE_CARRERA`)

Para cada carrera presente se suman sus créditos y se comparan con el total de la combinación. Viola la regla la primera carrera que supere su porcentaje máximo.

```prolog
viola_balance(combinacion(_, Cursos, Total), balance_carrera(Carrera)) :-
    member(curso(_, _, _, Carrera, _), Cursos),
    politica:max_porcentaje_carrera(Carrera, Max),
    creditos_por_carrera(Cursos, Carrera, CreditosCarrera),
    supera_porcentaje(CreditosCarrera, Total, Max).
```

## 6.2 Regla 2 — Límite por área (`LIMITE_AREA`)

Para cada área presente se cuentan **cursos** (no créditos ni grupos). Viola la regla un área con más de `N` cursos.

```text
cantidadCursosArea > max_cursos_area(N)  → limite_area(Area)
```

Si no hay `max_cursos_area/1` cargado se lanza `e3_policy(max_cursos_area_faltante)`, en lugar de dar la combinación por cumplida.

## 6.3 Regla 3 — Incompatibilidad (`INCOMPATIBILIDAD`)

Una combinación viola la regla si contiene a la vez dos cursos declarados incompatibles. El grupo no importa. La relación es simétrica y esa simetría vive en un único predicado:

```prolog
son_incompatibles(A, B) :- politica:incompatible(A, B).
son_incompatibles(A, B) :- politica:incompatible(B, A).
```

---

# 7. Primera regla violada

## 7.1 Orden oficial

```text
1. BALANCE_CARRERA
2. LIMITE_AREA
3. INCOMPATIBILIDAD
```

Si una combinación viola varias reglas, solo se reporta la primera según este orden.

```prolog
primera_violacion(C, R) :- viola_balance(C, R0), !, R = R0.
primera_violacion(C, R) :- viola_limite_area(C, R0), !, R = R0.
primera_violacion(C, R) :- viola_incompatibilidad(C, R0), !, R = R0.
```

## 7.2 Ejemplo real donde el orden cambia la razón

Combinación 16 del plan IE (datos reales de Racket), 9 créditos:

| Curso | Créditos | Carrera | Área |
|---|---:|---|---|
| QU1106 | 3 | quimica | ciencias_naturales |
| QU1102 | 1 | quimica | ciencias_naturales |
| CI1407 | 2 | lenguaje | comunicacion |
| FI2103 | 3 | fisica | ciencias_naturales |
| SE1221 | 0 | cultura_deporte | optativas |
| SE1106 | 0 | cultura_deporte | optativas |
| SE1107 | 0 | cultura_deporte | optativas |
| SE1201 | 0 | cultura_deporte | optativas |

Viola las **tres** reglas a la vez:

- Balance: química tiene 4 de 9 créditos → `400 > 9 × 40 = 360`.
- Área: `optativas` tiene 4 cursos y el máximo es 3.
- Incompatibilidad: contiene SE1106 y SE1107.

Con el orden oficial la razón es `BALANCE_CARRERA (quimica)`. Si se evaluara primero el límite de área, sería `LIMITE_AREA (optativas)`; si se evaluara primero la incompatibilidad, sería `INCOMPATIBILIDAD (SE1106, SE1107)`.

---

# 8. Uso del paradigma lógico

## 8.1 Corte

En `primera_violacion/2`, el corte tiene una sola responsabilidad: **una vez encontrada la primera regla violada, no buscar reglas posteriores como razón principal**. Sin el corte, el backtracking ofrecería también las razones de las reglas siguientes y una combinación tendría varias razones.

No se usa para ocultar errores ni para simular control procedural.

## 8.2 Negación por falla

El cumplimiento se expresa como ausencia de violación:

```prolog
cumple_balance(C)          :- \+ viola_balance(C, _).
cumple_limite_area(C)      :- \+ viola_limite_area(C, _).
cumple_incompatibilidad(C) :- \+ viola_incompatibilidad(C, _).

evaluar_combinacion(C, resultado(true, ninguna)) :-
    \+ primera_violacion(C, _).
```

"Cumple" significa exactamente "no se puede demostrar una violación". Es más claro y evita duplicar cada regla en una versión positiva.

## 8.3 Backtracking

Todas las combinaciones se recorren con backtracking sobre los hechos `combinacion/3`, y `findall/3` recolecta un resultado por cada una:

```prolog
evaluacion(Id, evaluado(Combinacion, Resultado)) :-
    combinacion(Id, Cursos, Total),
    Combinacion = combinacion(Id, Cursos, Total),
    evaluar_una(Combinacion, Resultado).

evaluar_todas(Evaluados) :-
    findall(E, evaluacion(_Id, E), Evaluados).
```

Dentro de las reglas, el backtracking también recorre las carreras, áreas y pares de cursos (`member/2`) hasta encontrar uno que viole la regla.

Invariante: si entran N combinaciones, salen N resultados. Ninguna combinación rechazada desaparece.

## 8.4 Predicado multimodo

```prolog
curso_en_combinacion(Id, Curso) :-
    combinacion(Id, Cursos, _),
    member(Curso, Cursos).
```

Una sola cláusula sirve para varios modos; el modo lo decide la unificación.

**Combinación conocida → enumerar cursos:**

```prolog
?- curso_en_combinacion(1, C).
C = curso('CE1101', 1, 3, computadores, computadores) ;
C = curso('MA1403', 4, 4, matematica, matematicas) ; ...
```

**Curso parcialmente conocido → encontrar combinaciones y completar atributos:**

```prolog
?- curso_en_combinacion(Id, curso('CE1101', G, Cr, Ca, A)).
Id = 1, G = 1, Cr = 3, Ca = computadores, A = computadores ; ...
```

**Buscar por un atributo:**

```prolog
?- curso_en_combinacion(Id, curso(Cod, _, _, _, matematicas)).
```

**Uso real en el proyecto:** al terminar, `main.pl` imprime en cuántas combinaciones aparece cada curso. Esa consulta (`frecuencia_cursos/1`) usa `curso_en_combinacion/2` con el código ligado y el `Id` como incógnita.

---

# 9. Política utilizada

Archivo: `data/policy/politica.pl`. Los valores pueden cambiarse sin modificar ningún predicado.

| Carrera | Máximo |
|---|---:|
| computadores, computacion, electronica, matematica | 60 % |
| fisica, quimica, lenguaje, sociales, electromecanica | 40 % |
| administracion, produccion_industrial, seguridad_laboral, materiales | 30 % |
| cultura_deporte | 100 % |

Los porcentajes son máximos independientes; no tienen que sumar 100.

```prolog
max_cursos_area(3).
```

## 9.1 Pares incompatibles y justificación

| Par | Justificación |
|---|---|
| `SE1221` – `SE1222` | Fútbol I y Fútbol sala: contenido deportivo equivalente. |
| `SE1106` – `SE1107` | Apreciación literaria y Apreciación de cine: apreciación artística con enfoque analítico similar. |

Ambos pares se ofrecen en los planes IC e IE.

---

# 10. Casos límite

## 10.1 Caso límite real: cursos de cero créditos

Los cursos de Cultura y Deporte (`SE`) tienen **0 créditos** en los planes reales. Tienen tres efectos:

- **Balance:** no aportan créditos a ninguna carrera, así que nunca hacen que `cultura_deporte` supere su máximo. Igual debe existir su porcentaje para pasar la validación de cobertura.
- **Límite por área:** cada uno cuenta como un curso. La combinación 16 de IC solo tiene 8 créditos, pero queda rechazada por `LIMITE_AREA (optativas)` porque incluye cuatro cursos `SE` de 0 créditos.
- **Combinación de cero créditos totales:** si todos los cursos tuvieran 0 créditos, `creditosTotales = 0`. Para evitar la división 0/0, la regla de balance se considera cumplida en ese caso.

## 10.2 Otros casos

- Combinación vacía: cumple las tres reglas.
- Entrada sin combinaciones: es válida y produce `"combinaciones": []`.
- Exactamente en el máximo (porcentaje o cantidad de cursos): cumple.

---

# 11. Formato de entrada (Racket → Prolog)

```json
{
  "schemaVersion": "3.0",
  "combinaciones": [
    {
      "selecciones": [
        { "curso": "CE1101", "grupo": 1, "creditos": 3,
          "carrera": "computadores", "area": "computadores" }
      ],
      "creditosTotales": 3
    }
  ]
}
```

# 12. Formato de salida (Prolog → C#)

Archivo `evaluacion_combinaciones.json`, versión `1.0`. Conserva cada combinación recibida, en el mismo orden, y agrega `cumple` y `razon`:

```json
{
  "schemaVersion": "1.0",
  "combinaciones": [
    {
      "selecciones": [ ... ],
      "creditosTotales": 7,
      "cumple": false,
      "razon": { "codigo": "BALANCE_CARRERA", "carrera": "matematica" }
    }
  ]
}
```

| Código | Datos |
|---|---|
| `BALANCE_CARRERA` | `carrera` |
| `LIMITE_AREA` | `area` |
| `INCOMPATIBILIDAD` | `cursoA`, `cursoB` |

Si la combinación cumple, `"razon": null`. Se eligió JSON porque la Etapa 4 lo lee directamente y porque conserva la jerarquía combinación → selecciones sin repetir datos.

---

# 13. Manejo de errores

Los errores externos se detectan en las fronteras de I/O y `main.pl` los convierte en un mensaje y un código de salida:

| Categoría | Código | Causa |
|---|---:|---|
| `E3_ARGS` | 2 | Cantidad incorrecta de argumentos |
| `E3_INPUT_IO` | 3 | No se pudo abrir o leer un archivo de entrada |
| `E3_JSON_SYNTAX` | 4 | El JSON no es sintácticamente válido |
| `E3_SCHEMA` | 5 | La estructura de Racket no cumple el contrato |
| `E3_POLICY` | 6 | Política inexistente, incompleta o inválida |
| `E3_OUTPUT_IO` | 7 | No se pudo escribir el archivo final |
| `E3_INTERNAL` | 10 | Fallo inesperado |

Una ejecución correcta termina con código 0.

---

# 14. Ejecución

Requisito: SWI-Prolog (probado con la versión 11.0.0).

```powershell
swipl -q -s src/main.pl -- <combinaciones.json> <politica.pl> <salida.json>
```

Ejemplo con datos reales:

```powershell
swipl -q -s src/main.pl -- tests/fixtures/integration/combinaciones_ic.json data/policy/politica.pl data/output/evaluacion_combinaciones.json
```

Salida en consola:

```text
Evaluacion completada: 48 combinaciones (28 cumplen, 20 rechazadas).
Cursos evaluados (combinaciones que los incluyen):
  CE1101: ...
Resultados escritos en: data/output/evaluacion_combinaciones.json
```

Resultados con los datos reales de ambos planes:

| Plan | Combinaciones | Cumplen | Balance | Área | Incompatibilidad |
|---|---:|---:|---:|---:|---:|
| IC | 48 | 28 | 16 | 1 | 3 |
| IE | 248 | 162 | 24 | 14 | 48 |

Las tres reglas se activan con datos reales.

---

# 15. Pruebas

Se usa `plunit`, incluido en SWI-Prolog. Desde la raíz del repositorio:

```powershell
foreach ($t in Get-ChildItem tests\unit\*_test.pl, tests\integration\*_test.pl) {
    swipl -q -s $t.FullName -g run_tests -t halt *> $null
    "{0,-35} exit={1}" -f $t.Name, $LASTEXITCODE
}
```

Un archivo individual:

```powershell
swipl -q -s .\tests\unit\evaluator_test.pl -g run_tests -t halt
```

| Archivo | Cubre |
|---|---|
| `combinations_loader_test` | versión, campos obligatorios, tipos, suma de créditos, entrada vacía |
| `policy_loader_test` | política válida e inválida, recarga, directivas, cobertura de carreras |
| `career_balance_test` | debajo, exacto y encima del máximo; una y varias carreras; cero créditos |
| `area_limit_test` | menos de N, exactamente N, N+1, varias áreas, cero créditos, política faltante |
| `incompatibility_test` | solo A, solo B, A y B, simetría, varios pares, sin pares |
| `evaluator_test` | primera violación con tres reglas, área + incompatibilidad, solo incompatibilidad |
| `evaluation_traversal_test` | N combinaciones → N resultados, orden por Id |
| `combination_queries_test` | modos del predicado multimodo y registro de combinaciones |
| `combination_summary_test` | frecuencia de cursos |
| `result_writer_test` | formato JSON, `razon: null`, códigos de razón, entrada vacía |
| `module_loading_test` | carga de todos los módulos |
| `integration/main_cli_test` | argumentos, códigos de salida y ejecución completa |
| `integration/flujo_real_test` | evaluación con las combinaciones reales de IC e IE |

Los 13 archivos terminan con código de salida 0.

---

# 16. Alcance de la Etapa 3

Prolog sí realiza:

```text
carga y validación de combinaciones
carga y validación de la política
balance entre carreras
límite de cursos por área
incompatibilidades
determinación de la primera regla violada
recorrido de todas las combinaciones
exportación de un resultado por combinación
```

No realiza:

```text
generación de combinaciones
cambio de grupos o cursos
cálculo de choques
validación de requisitos o correquisitos
filtrado por rango de créditos
inferencia de carreras o áreas
corrección de datos de etapas anteriores
```

---

# 17. Documentación adicional

Las decisiones detalladas de cada historia están en `docs/contracts/`:

| Contrato | Tema |
|---|---|
| `ContratoMaestroProlog.md` | arquitectura y fuente de verdad de la etapa |
| `ContratoKANE3-33` | arquitectura modular base |
| `ContratoKANE3-34` | carga de combinaciones |
| `ContratoKANE3-35` | carga de la política |
| `ContratoKANE3-36` | balance entre carreras |
| `ContratoKANE3-37` | límite por área |
| `ContratoKANE3-38` | incompatibilidades |
| `ContratoKANE3-39` | consultas multimodo |
| `ContratoKANE3-40` | primera regla violada |
| `ContratoKANE3-41` | recorrido por backtracking |
| `ContratoKANE3-42` | exportación JSON |
| `ContratoKANE3-43` | ejecución desde línea de comandos |
