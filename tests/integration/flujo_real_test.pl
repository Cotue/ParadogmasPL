:- begin_tests(flujo_real, [cleanup(limpiar_estado)]).

:- use_module('../../src/io/combinations_loader').
:- use_module('../../src/io/policy_loader').
:- use_module('../../src/domain/combination_queries').
:- use_module('../../src/domain/evaluator').
:- use_module('../../src/rules/area_limit').
:- use_module('../../src/rules/incompatibility').


% =========================================================
% Datos reales: salida de Racket generada desde el catalogo
% 3.0 de C, planes IC (Computadores) e IE (Electronica).
% =========================================================

politica_fija('tests/fixtures/integration/politica_flujo_real.pl').

ruta_plan(ic, 'tests/fixtures/integration/combinaciones_ic.json').
ruta_plan(ie, 'tests/fixtures/integration/combinaciones_ie.json').

limpiar_estado :-
    retractall(combination_queries:combinacion(_, _, _)),
    retractall(politica:max_porcentaje_carrera(_, _)),
    retractall(politica:max_cursos_area(_)),
    retractall(politica:incompatible(_, _)).

% cargar_plan(+Plan)
%
% Ejecuta la misma secuencia que main.pl, sin escribir archivo.
cargar_plan(Plan) :-
    limpiar_estado,
    ruta_plan(Plan, Ruta),
    politica_fija(Politica),
    cargar_combinaciones(Ruta, Combinaciones),
    cargar_politica(Politica),
    validar_cobertura_carreras(Combinaciones),
    registrar_combinaciones(Combinaciones).

% resultado_de(+Id, -Resultado)
resultado_de(Id, Resultado) :-
    evaluacion(Id, evaluado(_, Resultado)).

% combinacion_registrada(+Id, -Combinacion)
combinacion_registrada(Id, combinacion(Id, Cursos, Total)) :-
    combinacion(Id, Cursos, Total).

hay_aceptada_y_rechazada(Evaluados) :-
    memberchk(evaluado(_, resultado(true, ninguna)), Evaluados),
    memberchk(evaluado(_, resultado(false, _)), Evaluados).


% =========================================================
% Plan IC
% =========================================================

test(ic_cantidad_de_resultados_igual_a_entrada, [setup(cargar_plan(ic))]) :-
    evaluar_todas(Evaluados),
    length(Evaluados, N),
    N == 48.

test(ic_hay_aceptadas_y_rechazadas, [setup(cargar_plan(ic))]) :-
    evaluar_todas(Evaluados),
    hay_aceptada_y_rechazada(Evaluados).

% #17: CE1101 + CE1104 + CI1407 -> computadores 6/8 = 75% > 60%.
test(ic_balance_computadores, [setup(cargar_plan(ic))]) :-
    resultado_de(17, R),
    R == resultado(false, balance_carrera(computadores)).

% #33: CE1101 + CE1104 + MA1403 -> computadores 6/10 = 60%.
% Limite inclusivo: 6*100 =< 10*60 (600 =< 600) -> cumple.
test(ic_exactamente_en_el_limite_cumple, [setup(cargar_plan(ic))]) :-
    resultado_de(33, R),
    R == resultado(true, ninguna).

% #16: 4 cursos SE de 0 creditos (optativas) + SE1106 y SE1107.
% Viola area e incompatibilidad; por el orden se reporta area.
% Si la incompatibilidad se evaluara antes, la razon cambiaria.
test(ic_orden_de_reglas_reporta_area, [setup(cargar_plan(ic))]) :-
    resultado_de(16, R),
    R == resultado(false, limite_area(optativas)),
    combinacion_registrada(16, C),
    once(viola_incompatibilidad(C, RazonIncompatibilidad)),
    RazonIncompatibilidad == incompatibilidad('SE1106', 'SE1107').


% =========================================================
% Plan IE
% =========================================================

test(ie_cantidad_de_resultados_igual_a_entrada, [setup(cargar_plan(ie))]) :-
    evaluar_todas(Evaluados),
    length(Evaluados, N),
    N == 248.

test(ie_hay_aceptadas_y_rechazadas, [setup(cargar_plan(ie))]) :-
    evaluar_todas(Evaluados),
    hay_aceptada_y_rechazada(Evaluados).

test(ie_aparecen_las_tres_razones, [setup(cargar_plan(ie))]) :-
    evaluar_todas(Evaluados),
    memberchk(evaluado(_, resultado(false, balance_carrera(_))), Evaluados),
    memberchk(evaluado(_, resultado(false, limite_area(_))), Evaluados),
    memberchk(evaluado(_, resultado(false, incompatibilidad(_, _))), Evaluados).

% #16: viola las tres reglas a la vez; se reporta la primera.
%   quimica 4/9 = 44% > 40%, optativas 4 > 3, SE1106 y SE1107.
test(ie_tres_violaciones_reporta_balance, [setup(cargar_plan(ie))]) :-
    resultado_de(16, R),
    R == resultado(false, balance_carrera(quimica)),
    combinacion_registrada(16, C),
    once(viola_limite_area(C, limite_area(optativas))),
    once(viola_incompatibilidad(C, _)).

% #57: MI2101 + CI1407 + FI2103 + SE1221 + SE1222.
% Cumple balance y area; solo viola la incompatibilidad.
test(ie_solo_incompatibilidad, [setup(cargar_plan(ie))]) :-
    resultado_de(57, R),
    R == resultado(false, incompatibilidad('SE1221', 'SE1222')).

:- end_tests(flujo_real).
