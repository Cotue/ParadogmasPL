# Contrato KANE3-43 — Ejecución desde línea de comandos

**Historia:** KANE3-43  
**Etapa:** 3 — Paradigma lógico  
**Lenguaje:** SWI-Prolog  
**Módulo principal:** `src/main.pl`  
**Módulo modificado:** `src/domain/combination_queries.pl`  
**Estado:** Implementado

## 1. Objetivo

Permitir ejecutar la Etapa 3 mediante SWI-Prolog desde la línea de comandos, indicando el archivo de combinaciones, el archivo de política y el archivo de salida.

`main.pl` orquesta los módulos existentes y convierte los errores externos en mensajes comprensibles y códigos de salida.

`main.pl` no contiene reglas académicas.

---

## 2. Interfaz del ejecutable

```bash
swipl -q -s src/main.pl -- <combinaciones.json> <politica.pl> <salida.json>
```

Ejemplo:

```bash
swipl -q -s src/main.pl -- \
  tests/fixtures/policy/combinaciones_reales.json \
  data/policy/politica.pl \
  data/output/evaluacion_combinaciones.json
```

| Argumento | Descripción |
|---|---|
| `combinaciones.json` | Salida de Racket (schema `3.0`). |
| `politica.pl` | Archivo de política académica. |
| `salida.json` | Archivo que consumirá la Etapa 4 (C#). |

Las rutas relativas se resuelven desde el directorio donde se ejecuta el comando.

---

## 3. Interfaz pública del módulo

```prolog
:- module(main, [
    main/0,
    ejecutar/4
]).
```

### `ejecutar/4`

```prolog
ejecutar(+RutaCombinaciones, +RutaPolitica, +RutaSalida, -Resumen)
```

Ejecuta el flujo completo y devuelve:

```prolog
resumen(Total, Cumplen, Rechazadas, FrecuenciaCursos)
```

No imprime ni termina el programa. Los errores se propagan como excepciones.

### `main/0`

Lee los argumentos, llama a `ejecutar/4`, imprime el resumen o el error y termina con el código de salida correspondiente.

Es el único predicado del proyecto que imprime en consola y llama a `halt/1`.

---

## 4. Flujo de orquestación

```text
validar argumentos
    ↓
cargar_combinaciones/2      (KANE3-34)
    ↓
cargar_politica/1           (KANE3-35)
    ↓
validar_cobertura_carreras/1 (KANE3-35)
    ↓
registrar_combinaciones/1   (KANE3-39)
    ↓
evaluar_todas/1             (KANE3-41)
    ↓
escribir_resultados/2       (KANE3-42)
    ↓
construir resumen
    ↓
imprimir resumen y terminar con código 0
```

Las combinaciones se cargan antes que la política. Si ambos archivos son inválidos, se reporta primero el error de combinaciones.

---

## 5. Arranque automático

`main/0` se ejecuta automáticamente solo si la línea de comandos contiene `--`:

```prolog
invocado_como_cli :-
    current_prolog_flag(os_argv, OsArgv),
    memberchk('--', OsArgv).

:- if(invocado_como_cli).
:- initialization(main, main).
:- endif.
```

Razón:

```text
Las pruebas cargan main.pl sin --.
Sin esta condición, cargar main.pl desde una prueba
ejecutaría el programa y cerraría swipl.
```

Los argumentos del programa son los que aparecen después de `--`.

---

## 6. Validación de argumentos

Se requieren exactamente tres argumentos.

Con cualquier otra cantidad (cero, uno, dos, cuatro o más) se lanza:

```prolog
error(e3_args(cantidad_incorrecta(Cantidad)), _)
```

y se muestra el uso del programa.

---

## 7. Errores y códigos de salida

| Categoría | Código | Causa |
|---|---|---|
| éxito | `0` | Ejecución correcta. |
| `E3_ARGS` | `2` | Cantidad incorrecta de argumentos. |
| `E3_INPUT_IO` | `3` | El archivo de combinaciones no existe o no se puede leer. |
| `E3_JSON_SYNTAX` | `4` | El archivo de combinaciones no es JSON válido. |
| `E3_SCHEMA` | `5` | El JSON no cumple el contrato Racket → Prolog. |
| `E3_POLICY` | `6` | Política inexistente, inválida o sin porcentaje para una carrera presente. |
| `E3_OUTPUT_IO` | `7` | No se pudo crear o escribir el archivo de salida. |
| `E3_INTERNAL` | `10` | Error inesperado del programa. |

### 7.1 Clasificación

`clasificar_error/4` traduce cada excepción por unificación:

| Excepción | Categoría |
|---|---|
| `e3_args(_)` | `E3_ARGS` |
| `e3_input_io(_)` | `E3_INPUT_IO` |
| `existence_error(source_sink, _)` | `E3_INPUT_IO` |
| `permission_error(_, source_sink, _)` | `E3_INPUT_IO` |
| `io_error(_, _)` | `E3_INPUT_IO` |
| `syntax_error(_)` | `E3_JSON_SYNTAX` |
| `e3_schema(_)` | `E3_SCHEMA` |
| `e3_policy(_)` | `E3_POLICY` |
| `e3_output_io(_)` | `E3_OUTPUT_IO` |
| cualquier otra | `E3_INTERNAL` |

Los errores de sintaxis de la política no llegan como `syntax_error`: `policy_loader` los convierte en `e3_policy(sintaxis(_))`. Por eso un `syntax_error` sin convertir solo puede provenir del JSON de combinaciones.

### 7.2 Casos especiales de entrada

- Antes de leer el JSON se verifica que el archivo exista. Si no existe: `e3_input_io(archivo_inexistente(Ruta))`.
- Si la raíz del JSON u otro elemento que debía ser objeto no lo es, `get_dict/3` lanza `type_error(dict, _)`. `main.pl` lo convierte en `e3_schema(se_esperaba_objeto(Valor))`, porque es un problema de estructura de la entrada y no del programa.

### 7.3 Formato del mensaje

Los errores se imprimen en la salida de error (`stderr`):

```text
E3_POLICY: La carrera quimica aparece en las combinaciones pero no tiene politica definida
  detalle: carrera_sin_porcentaje(quimica)
```

---

## 8. Separación entre errores y lógica

Los módulos de dominio, reglas y carga:

```text
no imprimen errores
no terminan el programa
lanzan excepciones estructuradas
```

`main.pl` es el único responsable de:

```text
capturar excepciones
imprimir mensajes
definir el código de salida
```

Esto cumple el Contrato Maestro §53.

---

## 9. Resumen de ejecución

Una ejecución correcta imprime en la salida estándar:

```text
Evaluacion completada: 83 combinaciones (X cumplen, Y rechazadas).
Cursos evaluados (combinaciones que los incluyen):
  CE1101: N
  ...
Resultados escritos en: data/output/evaluacion_combinaciones.json
```

El conteo de aceptadas y rechazadas se obtiene leyendo los veredictos ya calculados. No se ejecutan reglas nuevamente.

El resumen es informativo. La Etapa 4 consume únicamente el archivo JSON.

---

## 10. Uso real del predicado multimodo

La frecuencia de cursos del resumen se calcula con el predicado multimodo `curso_en_combinacion/2`, cumpliendo el Contrato Maestro §44: el predicado se utiliza en funcionalidad real y no solo para la rúbrica.

Se agregaron a `combination_queries.pl`:

```prolog
cursos_registrados(-Codigos)
combinaciones_con_curso(+Codigo, -Cantidad)
frecuencia_cursos(-Pares)
```

| Predicado | Uso de `curso_en_combinacion/2` |
|---|---|
| `cursos_registrados/1` | `Id` libre y curso parcialmente conocido: enumera todos los códigos. |
| `combinaciones_con_curso/2` | Código conocido, `Id` como incógnita: encuentra las combinaciones que contienen el curso. |

Ejemplo:

```prolog
?- frecuencia_cursos(Pares).
Pares = ['CE1101'-50, 'CE1104'-36, ...].
```

Los dos modos del predicado también quedan demostrados en las pruebas:

```prolog
% Modo 1: combinación conocida -> enumerar cursos
?- curso_en_combinacion(2, Curso).

% Modo 2: curso parcialmente conocido -> encontrar combinaciones
?- curso_en_combinacion(Id, curso('CE1101', Grupo, _, _, _)).
```

---

## 11. Responsabilidades que no pertenecen a KANE3-43

Esta historia no implementa:

- reglas académicas;
- validación del schema (KANE3-34);
- validación de la política (KANE3-35);
- evaluación de combinaciones (KANE3-40 y KANE3-41);
- formato del JSON de salida (KANE3-42);
- interfaz de la Etapa 4.

---

## 12. Pruebas

### 12.1 Resumen de cursos

```text
tests/unit/combination_summary_test.pl
```

- códigos registrados distintos y ordenados;
- sin combinaciones produce lista vacía;
- conteo de combinaciones por curso;
- curso inexistente produce cero;
- frecuencia de cursos;
- frecuencia sin combinaciones;
- modo 1 del multimodo: combinación conocida enumera cursos;
- modo 2 del multimodo: curso conocido encuentra combinaciones.

Resultado:

```text
8 / 8 pruebas pasan correctamente
```

### 12.2 Integración del ejecutable

```text
tests/integration/main_cli_test.pl
```

Las pruebas ejecutan `swipl` como proceso independiente, igual que un usuario, y verifican el código de salida:

| Prueba | Código esperado |
|---|---|
| ejecución correcta con el JSON real | `0` |
| entrada vacía | `0` |
| sin argumentos | `2` |
| dos argumentos | `2` |
| cuatro argumentos | `2` |
| archivo de entrada inexistente | `3` |
| JSON mal formado | `4` |
| versión de schema no soportada | `5` |
| raíz JSON que no es objeto | `5` |
| política inválida | `6` |
| política inexistente | `6` |
| carrera sin porcentaje | `6` |
| salida en carpeta inexistente | `7` |

Además, `ejecutar/4` se prueba dentro del proceso para verificar que devuelve el resumen sin imprimir ni terminar el programa.

En la ejecución correcta se verifica que la cantidad de combinaciones de salida coincide con la de entrada.

Resultado:

```text
14 / 14 pruebas pasan correctamente
```

---

## 13. Ejecución de pruebas

Desde la raíz del repositorio:

```powershell
swipl -q -s .\tests\unit\combination_summary_test.pl -g run_tests -t halt
swipl -q -s .\tests\integration\main_cli_test.pl -g run_tests -t halt
```

Regresión completa:

```powershell
$fallos = @()
Get-ChildItem .\tests -Recurse -Filter "*_test.pl" | ForEach-Object {
    Write-Host "`n== $($_.Name)" -ForegroundColor Cyan
    swipl -q -s $_.FullName -g run_tests -t halt
    if ($LASTEXITCODE -ne 0) { $fallos += $_.Name }
}
if ($fallos.Count -eq 0) { Write-Host "`nTODAS LAS SUITES PASARON" -ForegroundColor Green }
else { Write-Host "`nFALLARON: $($fallos -join ', ')" -ForegroundColor Red }
```

Resultado verificado:

```text
TODAS LAS SUITES PASARON
```

---

## 14. Criterios de aceptación verificados

1. El programa se ejecuta mediante `swipl`.
2. Recibe tres rutas: combinaciones, política y salida.
3. Valida la cantidad de argumentos.
4. `main.pl` orquesta cargar combinaciones, cargar política, evaluar y exportar.
5. `main.pl` no contiene reglas académicas.
6. Se contemplan `E3_ARGS`, `E3_INPUT_IO`, `E3_JSON_SYNTAX`, `E3_SCHEMA`, `E3_POLICY` y `E3_OUTPUT_IO`.
7. Una ejecución correcta finaliza con código `0`.
8. Un error externo produce un código distinto de `0`.
9. Los módulos de dominio no imprimen ni terminan el programa.
10. Existe una prueba de integración del ejecutable.

---

## 15. Resultado

KANE3-43 completa el flujo ejecutable de la Etapa 3:

```text
combinaciones JSON (Racket)
        +
politica.pl
        ↓
swipl -q -s src/main.pl -- ...
        ↓
evaluacion_combinaciones.json (Etapa 4 — C#)
```

con errores clasificados, códigos de salida definidos y el predicado multimodo utilizado en funcionalidad real.
