:- module(main, [
    main/0,
    ejecutar/4
]).

:- use_module('io/combinations_loader.pl', [cargar_combinaciones/2]).
:- use_module('io/policy_loader.pl', [
    cargar_politica/1,
    validar_cobertura_carreras/1
]).
:- use_module('io/result_writer.pl', [escribir_resultados/2]).

:- use_module('domain/evaluator.pl', [evaluar_todas/1]).
:- use_module('domain/combination_queries.pl', [
    registrar_combinaciones/1,
    frecuencia_cursos/1
]).


:- use_module('rules/career_balance.pl', []).
:- use_module('rules/area_limit.pl', []).
:- use_module('rules/incompatibility.pl', []).

:- use_module(library(aggregate)).
:- use_module(library(lists)).




ejecutar(RutaCombinaciones, RutaPolitica, RutaSalida, Resumen) :-
    cargar_entrada(RutaCombinaciones, Combinaciones),
    cargar_politica(RutaPolitica),
    validar_cobertura_carreras(Combinaciones),
    registrar_combinaciones(Combinaciones),
    evaluar_todas(Evaluados),
    escribir_resultados(RutaSalida, Evaluados),
    construir_resumen(Evaluados, Resumen).



cargar_entrada(Ruta, Combinaciones) :-
    (   exists_file(Ruta)
    ->  true
    ;   throw(
            error(
                e3_input_io(archivo_inexistente(Ruta)),
                context(main/0, 'No existe el archivo de combinaciones')
            )
        )
    ),
    catch(
        cargar_combinaciones(Ruta, Combinaciones),
        error(type_error(dict, Valor), _),
        throw(
            error(
                e3_schema(se_esperaba_objeto(Valor)),
                context(main/0, 'El JSON no tiene la estructura esperada')
            )
        )
    ).




construir_resumen(
    Evaluados,
    resumen(Total, Cumplen, Rechazadas, Frecuencias)
) :-
    length(Evaluados, Total),
    aggregate_all(
        count,
        member(evaluado(_, resultado(true, _)), Evaluados),
        Cumplen
    ),
    Rechazadas is Total - Cumplen,
    frecuencia_cursos(Frecuencias).



main :-
    argumentos_cli(Argumentos),
    (   catch(ejecutar_cli(Argumentos), Error, terminar_con_error(Error))
    ->  halt(0)
    ;   format(user_error, "E3_INTERNAL: la ejecucion fallo sin producir resultado~n", []),
        halt(10)
    ).


argumentos_cli(Argumentos) :-
    current_prolog_flag(os_argv, OsArgv),
    (   append(_, ['--' | Argumentos], OsArgv)
    ->  true
    ;   Argumentos = []
    ).


% ejecutar_cli(+Argumentos)
ejecutar_cli(Argumentos) :-
    validar_argumentos(Argumentos, RutaCombinaciones, RutaPolitica, RutaSalida),
    ejecutar(RutaCombinaciones, RutaPolitica, RutaSalida, Resumen),
    mostrar_resumen(RutaSalida, Resumen).


% validar_argumentos(+Argumentos, -Combinaciones, -Politica, -Salida)
validar_argumentos([Combinaciones, Politica, Salida], Combinaciones, Politica, Salida) :-
    !.

validar_argumentos(Argumentos, _, _, _) :-
    length(Argumentos, Cantidad),
    throw(
        error(
            e3_args(cantidad_incorrecta(Cantidad)),
            context(main/0, 'Se esperaban exactamente 3 argumentos')
        )
    ).



mostrar_resumen(RutaSalida, resumen(Total, Cumplen, Rechazadas, Frecuencias)) :-
    format("Evaluacion completada: ~d combinaciones (~d cumplen, ~d rechazadas).~n",
           [Total, Cumplen, Rechazadas]),
    (   Frecuencias == []
    ->  true
    ;   format("Cursos evaluados (combinaciones que los incluyen):~n", []),
        forall(
            member(Codigo-Cantidad, Frecuencias),
            format("  ~w: ~d~n", [Codigo, Cantidad])
        )
    ),
    format("Resultados escritos en: ~w~n", [RutaSalida]).


% terminar_con_error(+Error)
%
% Convierte una excepcion en mensaje y codigo de salida.
terminar_con_error(Error) :-
    clasificar_error(Error, Categoria, Codigo, Detalle),
    mensaje_de(Error, Mensaje),
    format(user_error, "~w: ~w~n  detalle: ~q~n", [Categoria, Mensaje, Detalle]),
    (   Categoria == 'E3_ARGS'
    ->  mostrar_uso
    ;   true
    ),
    halt(Codigo).



clasificar_error(error(e3_args(D), _), 'E3_ARGS', 2, D) :- !.
clasificar_error(error(e3_input_io(D), _), 'E3_INPUT_IO', 3, D) :- !.
clasificar_error(error(existence_error(source_sink, F), _), 'E3_INPUT_IO', 3, archivo_inexistente(F)) :- !.
clasificar_error(error(permission_error(_, source_sink, F), _), 'E3_INPUT_IO', 3, sin_permiso(F)) :- !.
clasificar_error(error(io_error(Op, S), _), 'E3_INPUT_IO', 3, io_error(Op, S)) :- !.
clasificar_error(error(syntax_error(D), _), 'E3_JSON_SYNTAX', 4, D) :- !.
clasificar_error(error(e3_schema(D), _), 'E3_SCHEMA', 5, D) :- !.
clasificar_error(error(e3_policy(D), _), 'E3_POLICY', 6, D) :- !.
clasificar_error(error(e3_output_io(D), _), 'E3_OUTPUT_IO', 7, D) :- !.
clasificar_error(Error, 'E3_INTERNAL', 10, Error).


% mensaje_de(+Error, -Mensaje)
mensaje_de(error(_, context(_, Mensaje)), Mensaje) :-
    atomic(Mensaje),
    !.
mensaje_de(_, 'Error durante la ejecucion').


mostrar_uso :-
    format(user_error,
           "Uso: swipl -q -s src/main.pl -- <combinaciones.json> <politica.pl> <salida.json>~n",
           []).



invocado_como_cli :-
    current_prolog_flag(os_argv, OsArgv),
    memberchk('--', OsArgv).

:- if(invocado_como_cli).
:- initialization(main, main).
:- endif.
