:- begin_tests(main_cli, [cleanup(limpiar_estado)]).

:- use_module(library(process)).
:- use_module(library(http/json)).
:- use_module('../../src/main').


% =========================================================
% Utilidades
% =========================================================

entrada_real('tests/fixtures/policy/combinaciones_reales.json').
politica_real('data/policy/politica.pl').

limpiar_estado :-
    retractall(combination_queries:combinacion(_, _, _)),
    retractall(politica:max_porcentaje_carrera(_, _)),
    retractall(politica:max_cursos_area(_)),
    retractall(politica:incompatible(_, _)).

% ejecutar_cli(+Argumentos, -CodigoSalida)
%
% Ejecuta el programa como proceso independiente:
%   swipl -q -s src/main.pl -- Argumentos...
ejecutar_cli(Argumentos, Codigo) :-
    current_prolog_flag(executable, Swipl),
    append(['-q', '-s', 'src/main.pl', '--'], Argumentos, Opciones),
    process_create(Swipl, Opciones, [
        stdout(null),
        stderr(null),
        process(Pid)
    ]),
    process_wait(Pid, exit(Codigo)).

archivo_temporal(Archivo) :-
    tmp_file_stream(text, Archivo, Stream),
    close(Stream).

archivo_con_contenido(Contenido, Archivo) :-
    tmp_file_stream(text, Archivo, Stream),
    write(Stream, Contenido),
    close(Stream).

borrar_si_existe(Archivo) :-
    (   exists_file(Archivo)
    ->  delete_file(Archivo)
    ;   true
    ).

leer_json(Ruta, Json) :-
    setup_call_cleanup(
        open(Ruta, read, Stream, [encoding(utf8)]),
        json_read_dict(Stream, Json),
        close(Stream)
    ).


% =========================================================
% Ejecucion correcta
% =========================================================

test(ejecucion_correcta_termina_con_codigo_0) :-
    entrada_real(Entrada),
    politica_real(Politica),
    archivo_temporal(Salida),
    setup_call_cleanup(
        true,
        (   ejecutar_cli([Entrada, Politica, Salida], Codigo),
            Codigo == 0,
            leer_json(Entrada, JsonEntrada),
            leer_json(Salida, JsonSalida),
            get_dict(combinaciones, JsonEntrada, CombEntrada),
            get_dict(combinaciones, JsonSalida, CombSalida),
            length(CombEntrada, N),
            length(CombSalida, N),
            N > 0
        ),
        borrar_si_existe(Salida)
    ).

test(entrada_vacia_termina_con_codigo_0) :-
    archivo_con_contenido("{\"schemaVersion\":\"3.0\",\"combinaciones\":[]}", Entrada),
    politica_real(Politica),
    archivo_temporal(Salida),
    setup_call_cleanup(
        true,
        (   ejecutar_cli([Entrada, Politica, Salida], Codigo),
            Codigo == 0,
            leer_json(Salida, JsonSalida),
            get_dict(combinaciones, JsonSalida, [])
        ),
        (   borrar_si_existe(Entrada),
            borrar_si_existe(Salida)
        )
    ).

% ejecutar/4 se puede usar dentro del proceso: no imprime ni
% termina el programa, y devuelve el resumen.
test(ejecutar_en_proceso_devuelve_resumen, [setup(limpiar_estado)]) :-
    entrada_real(Entrada),
    politica_real(Politica),
    archivo_temporal(Salida),
    setup_call_cleanup(
        true,
        (   ejecutar(Entrada, Politica, Salida,
                     resumen(Total, Cumplen, Rechazadas, Frecuencias)),
            Total > 0,
            Total =:= Cumplen + Rechazadas,
            Frecuencias \== []
        ),
        borrar_si_existe(Salida)
    ).


% =========================================================
% E3_ARGS (codigo 2)
% =========================================================

test(sin_argumentos_codigo_2) :-
    ejecutar_cli([], Codigo),
    Codigo == 2.

test(dos_argumentos_codigo_2) :-
    ejecutar_cli([a, b], Codigo),
    Codigo == 2.

test(cuatro_argumentos_codigo_2) :-
    ejecutar_cli([a, b, c, d], Codigo),
    Codigo == 2.


% =========================================================
% E3_INPUT_IO (codigo 3)
% =========================================================

test(entrada_inexistente_codigo_3) :-
    politica_real(Politica),
    ejecutar_cli(['tests/fixtures/no_existe.json', Politica, 'no_se_escribe.json'], Codigo),
    Codigo == 3.


% =========================================================
% E3_JSON_SYNTAX (codigo 4)
% =========================================================

test(json_mal_formado_codigo_4) :-
    archivo_con_contenido("{ \"schemaVersion\": ", Entrada),
    politica_real(Politica),
    setup_call_cleanup(
        true,
        (   ejecutar_cli([Entrada, Politica, 'no_se_escribe.json'], Codigo),
            Codigo == 4
        ),
        borrar_si_existe(Entrada)
    ).


% =========================================================
% E3_SCHEMA (codigo 5)
% =========================================================

test(version_no_soportada_codigo_5) :-
    archivo_con_contenido("{\"schemaVersion\":\"2.0\",\"combinaciones\":[]}", Entrada),
    politica_real(Politica),
    setup_call_cleanup(
        true,
        (   ejecutar_cli([Entrada, Politica, 'no_se_escribe.json'], Codigo),
            Codigo == 5
        ),
        borrar_si_existe(Entrada)
    ).

test(raiz_que_no_es_objeto_codigo_5) :-
    archivo_con_contenido("[1, 2, 3]", Entrada),
    politica_real(Politica),
    setup_call_cleanup(
        true,
        (   ejecutar_cli([Entrada, Politica, 'no_se_escribe.json'], Codigo),
            Codigo == 5
        ),
        borrar_si_existe(Entrada)
    ).


% =========================================================
% E3_POLICY (codigo 6)
% =========================================================

test(politica_invalida_codigo_6) :-
    entrada_real(Entrada),
    archivo_temporal(Salida),
    setup_call_cleanup(
        true,
        (   ejecutar_cli([Entrada, 'tests/fixtures/policy/politica_invalida_parcial.pl', Salida], Codigo),
            Codigo == 6
        ),
        borrar_si_existe(Salida)
    ).

test(politica_inexistente_codigo_6) :-
    entrada_real(Entrada),
    ejecutar_cli([Entrada, 'tests/fixtures/policy/no_existe.pl', 'no_se_escribe.json'], Codigo),
    Codigo == 6.

% El JSON real tiene fisica y quimica; esta politica no las cubre.
test(carrera_sin_porcentaje_codigo_6) :-
    entrada_real(Entrada),
    ejecutar_cli([Entrada, 'tests/fixtures/policy/politica_sin_incompatibles.pl', 'no_se_escribe.json'], Codigo),
    Codigo == 6.


% =========================================================
% E3_OUTPUT_IO (codigo 7)
% =========================================================

test(salida_en_carpeta_inexistente_codigo_7) :-
    entrada_real(Entrada),
    politica_real(Politica),
    ejecutar_cli([Entrada, Politica, 'tests/fixtures/carpeta_inexistente/salida.json'], Codigo),
    Codigo == 7.

:- end_tests(main_cli).
