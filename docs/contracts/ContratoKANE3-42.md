# Contrato KANE3-42 — Exportación de resultados a JSON para Java

**Historia:** KANE3-42  
**Etapa:** 3 — Paradigma lógico  
**Lenguaje:** SWI-Prolog  
**Módulo principal:** `src/io/result_writer.pl`  
**Estado:** Implementado

## 1. Objetivo

Transformar las evaluaciones producidas por Prolog en un archivo JSON consumible por la Etapa 4 (Java).

Cada combinación recibida se exporta con su veredicto (`cumple`) y su primera razón de rechazo (`razon`), de modo que Java no necesite ejecutar nuevamente las políticas.

Esta historia corresponde únicamente a la frontera de salida entre Prolog y Java.

No evalúa reglas ni modifica combinaciones.

---

## 2. Interfaz pública

El módulo exporta:

```prolog
escribir_resultados/2
evaluados_a_json/2
```

Uso conceptual:

```prolog
escribir_resultados(+RutaArchivo, +Evaluados)
evaluados_a_json(+Evaluados, -Json)
```

Donde:

- `RutaArchivo` es la ruta del archivo de salida.
- `Evaluados` es la lista producida por `evaluar_todas/1` (KANE3-41).
- `Json` es el dict que representa el archivo de salida.

Ejemplo:

```prolog
?- evaluar_todas(Evaluados),
   escribir_resultados('data/output/evaluacion_combinaciones.json', Evaluados).
```

`evaluados_a_json/2` es una conversión pura, sin I/O. `escribir_resultados/2` la utiliza y luego escribe el archivo.

---

## 3. Entrada del writer

Cada elemento de `Evaluados` tiene la forma:

```prolog
evaluado(
    combinacion(Id, Cursos, CreditosTotales),
    Resultado
)
```

con:

```prolog
Resultado = resultado(true, ninguna)
Resultado = resultado(false, Razon)
```

y:

```prolog
Razon = balance_carrera(Carrera)
Razon = limite_area(Area)
Razon = incompatibilidad(CursoA, CursoB)
```

---

## 4. Formato de salida

El formato elegido es JSON.

Versión:

```json
"schemaVersion": "1.0"
```

Estructura:

```json
{
  "schemaVersion": "1.0",
  "combinaciones": [
    {
      "selecciones": [
        {
          "curso": "CE1101",
          "grupo": 1,
          "creditos": 3,
          "carrera": "computadores",
          "area": "computadores"
        }
      ],
      "creditosTotales": 3,
      "cumple": true,
      "razon": null
    }
  ]
}
```

### Justificación del formato

- Es el mismo formato que Racket usa para entregar las combinaciones, por lo que la estructura de `selecciones` se conserva sin transformaciones.
- Representa naturalmente estructuras anidadas (combinación → selecciones → razón).
- Distingue tipos: números, booleanos (`true`/`false`) y ausencia de valor (`null`).
- Java dispone de bibliotecas estándar para leerlo.
- SWI-Prolog lo escribe con `library(http/json)`, sin dependencias externas.

---

## 5. Conservación de la combinación

Para cada combinación se conservan:

```text
selecciones (curso, grupo, creditos, carrera, area)
creditosTotales
```

en el mismo orden en que fueron recibidas.

Se agregan:

```text
cumple
razon
```

El `Id` interno no se exporta. Es un identificador de trazabilidad de la ejecución (Contrato Maestro §25). Java identifica cada combinación por su posición en la lista.

Los átomos (`curso`, `carrera`, `area` y los campos de la razón) se convierten a texto antes de escribir, para que un valor como `true` o `null` nunca se confunda con una constante JSON.

---

## 6. Veredicto y razón

| Resultado interno | `cumple` | `razon` |
|---|---|---|
| `resultado(true, ninguna)` | `true` | `null` |
| `resultado(false, balance_carrera(C))` | `false` | `{"codigo": "BALANCE_CARRERA", "carrera": C}` |
| `resultado(false, limite_area(A))` | `false` | `{"codigo": "LIMITE_AREA", "area": A}` |
| `resultado(false, incompatibilidad(X, Y))` | `false` | `{"codigo": "INCOMPATIBILIDAD", "cursoA": X, "cursoB": Y}` |

Ejemplos:

```json
{
  "codigo": "BALANCE_CARRERA",
  "carrera": "matematica"
}
```

```json
{
  "codigo": "LIMITE_AREA",
  "area": "ciencias_naturales"
}
```

```json
{
  "codigo": "INCOMPATIBILIDAD",
  "cursoA": "CE1101",
  "cursoB": "MA1403"
}
```

Invariantes:

```text
cumple = true  → razon = null
cumple = false → existe exactamente una razon
```

---

## 7. El writer no ejecuta reglas

El writer copia el veredicto calculado por el evaluador.

No consulta:

```text
reglas
política
hechos de combinaciones
```

Esto se verifica con una prueba que, sin política cargada, exporta una razón que no corresponde a los cursos de la combinación: el writer la copia tal cual.

---

## 8. Orden y cantidad

La conversión recorre la lista recursivamente: cada elemento de entrada produce exactamente un elemento de salida.

Invariante (Contrato Maestro §50):

```text
cantidadCombinacionesEntrada = cantidadResultadosSalida
```

El orden de las combinaciones se conserva.

El orden de las claves dentro de cada objeto JSON lo determina SWI-Prolog y puede variar. Esto no afecta a Java, que lee los campos por nombre.

---

## 9. Entrada vacía

Una lista vacía produce:

```json
{
  "schemaVersion": "1.0",
  "combinaciones": []
}
```

No constituye un error.

---

## 10. Uso del corte

Las cláusulas de conversión tienen la forma:

```text
cláusula del caso válido  → corte → conversión
cláusula final            → error
```

El corte evita que, después de convertir correctamente un elemento, el backtracking llegue a la cláusula de error.

---

## 11. Errores

### 11.1 Error de escritura

Si el archivo no puede crearse o escribirse:

```prolog
error(
    e3_output_io(escritura_fallida(Ruta, Causa)),
    context(escribir_resultados/2, Mensaje)
)
```

Corresponde a la categoría `E3_OUTPUT_IO` del Contrato Maestro (§52).

### 11.2 Resultado interno inválido

Si el writer recibe un término con forma inesperada:

```prolog
error(
    e3_resultado(Detalle),
    context(evaluados_a_json/2, Mensaje)
)
```

| Detalle | Condición |
|---|---|
| `evaluado_invalido(T)` | El elemento no tiene la forma `evaluado/2`. |
| `cursos_invalidos(T)` | La lista de cursos no es una lista. |
| `curso_invalido(T)` | Un curso no tiene la forma `curso/5`. |
| `resultado_invalido(T)` | El resultado no es `resultado(true, ninguna)` ni `resultado(false, _)`. |
| `razon_desconocida(T)` | La razón no es una de las tres soportadas. |

`e3_resultado` indica una violación del contrato interno entre el evaluador y el writer. Con el evaluador actual no debería ocurrir.

La conversión se realiza antes de abrir el archivo, por lo que un resultado inválido nunca se reporta como error de escritura.

El módulo no imprime errores ni termina el programa.

---

## 12. Responsabilidades que no pertenecen a KANE3-42

Esta historia no implementa:

- evaluación de reglas;
- selección de primera violación;
- recorrido de combinaciones;
- validación del schema de entrada;
- orquestación de `main.pl`;
- presentación de errores al usuario;
- interfaz de Java.

---

## 13. Pruebas

Las pruebas unitarias se encuentran en:

```text
tests/unit/result_writer_test.pl
```

Casos cubiertos:

- entrada vacía genera JSON vacío;
- combinación que cumple produce `cumple: true` y `razon: null`;
- se conservan selecciones y `creditosTotales`;
- el `Id` interno no se exporta;
- razón `BALANCE_CARRERA`;
- razón `LIMITE_AREA`;
- razón `INCOMPATIBILIDAD`;
- orden y cantidad se conservan;
- el writer no reevalúa reglas;
- razón desconocida lanza error;
- resultado inválido lanza error;
- el archivo escrito es JSON válido y se puede leer de nuevo;
- archivo vacío es JSON válido;
- ruta inválida lanza `e3_output_io`;
- integración completa: JSON real de Racket → evaluación → JSON de salida, comparando cada selección y `creditosTotales` contra la entrada y verificando la coherencia de cada veredicto.

Las pruebas que escriben archivos usan archivos temporales y los eliminan al terminar.

Al cierre de la historia:

```text
15 / 15 pruebas pasan correctamente
```

---

## 14. Ejecución de pruebas

Desde la raíz del repositorio:

```powershell
swipl -q -s .\tests\unit\result_writer_test.pl -g run_tests -t halt
```

Regresión completa:

```powershell
Get-ChildItem .\tests -Recurse -Filter "*_test.pl" | ForEach-Object {
    swipl -q -s $_.FullName -g run_tests -t halt
    if ($LASTEXITCODE -ne 0) { throw "ERROR en $($_.Name)" }
}
```

Una ejecución correcta debe terminar con código de salida:

```text
0
```

---

## 15. Criterios de aceptación verificados

1. La salida utiliza JSON.
2. Se conserva cada combinación recibida.
3. Se conservan sus selecciones.
4. Se conserva `creditosTotales`.
5. Se agregan `cumple` y `razon`.
6. Si la combinación cumple: `"cumple": true` y `"razon": null`.
7. Si no cumple, `razon` contiene exactamente la primera violación.
8. Se soportan `BALANCE_CARRERA`, `LIMITE_AREA` e `INCOMPATIBILIDAD`.
9. El writer no ejecuta nuevamente las reglas.
10. El orden de las combinaciones se conserva.
11. La cantidad de elementos de salida coincide con la entrada.
12. Una entrada vacía genera un JSON válido vacío.

---

## 16. Resultado

KANE3-42 deja establecida la frontera de salida entre Prolog y Java.

A partir de esta historia, el flujo completo dentro de Prolog es:

```text
cargar_combinaciones/2
    ↓
cargar_politica/1
    ↓
validar_cobertura_carreras/1
    ↓
registrar_combinaciones/1
    ↓
evaluar_todas/1
    ↓
escribir_resultados/2
```

Queda pendiente su orquestación desde `main.pl`.
