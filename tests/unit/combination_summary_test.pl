:- begin_tests(combination_summary, [cleanup(limpiar_combinaciones)]).

:- use_module('../../src/domain/combination_queries').


% =========================================================
% Preparacion
% =========================================================

limpiar_combinaciones :-
    retractall(combination_queries:combinacion(_, _, _)).

% registrar_ejemplo
%
% 1: CE1101 + MA1403
% 2: CE1101 + CE1104
% 3: MA1403
registrar_ejemplo :-
    limpiar_combinaciones,
    registrar_combinaciones([
        combinacion(1, [
            curso('CE1101', 1, 3, computadores, computadores),
            curso('MA1403', 4, 4, matematica, matematicas)
        ], 7),
        combinacion(2, [
            curso('CE1101', 2, 3, computadores, computadores),
            curso('CE1104', 1, 3, computadores, computadores)
        ], 6),
        combinacion(3, [
            curso('MA1403', 1, 4, matematica, matematicas)
        ], 4)
    ]).


% =========================================================
% Resumen de cursos
% =========================================================

test(cursos_registrados_distintos_y_ordenados, [setup(registrar_ejemplo)]) :-
    cursos_registrados(Codigos),
    Codigos == ['CE1101', 'CE1104', 'MA1403'].

test(cursos_registrados_sin_combinaciones, [setup(limpiar_combinaciones)]) :-
    cursos_registrados(Codigos),
    Codigos == [].

test(combinaciones_con_curso_cuenta_por_codigo, [setup(registrar_ejemplo)]) :-
    combinaciones_con_curso('CE1101', N1),
    N1 == 2,
    combinaciones_con_curso('CE1104', N2),
    N2 == 1,
    combinaciones_con_curso('MA1403', N3),
    N3 == 2.

test(combinaciones_con_curso_inexistente_es_cero, [setup(registrar_ejemplo)]) :-
    combinaciones_con_curso('XX0000', N),
    N == 0.

test(frecuencia_cursos, [setup(registrar_ejemplo)]) :-
    frecuencia_cursos(Pares),
    Pares == ['CE1101'-2, 'CE1104'-1, 'MA1403'-2].

test(frecuencia_sin_combinaciones, [setup(limpiar_combinaciones)]) :-
    frecuencia_cursos(Pares),
    Pares == [].


% =========================================================
% Los dos modos del predicado multimodo
% =========================================================

% Modo 1: combinacion conocida -> enumerar sus cursos.
test(modo_combinacion_conocida_enumera_cursos, [setup(registrar_ejemplo)]) :-
    findall(Codigo, curso_en_combinacion(2, curso(Codigo, _, _, _, _)), Codigos),
    Codigos == ['CE1101', 'CE1104'].

% Modo 2: curso parcialmente conocido -> encontrar combinaciones
% y unificar el resto de sus atributos (aqui, el grupo).
test(modo_curso_conocido_encuentra_combinaciones, [setup(registrar_ejemplo)]) :-
    findall(Id-Grupo, curso_en_combinacion(Id, curso('CE1101', Grupo, _, _, _)), Pares),
    Pares == [1-1, 2-2].

:- end_tests(combination_summary).
