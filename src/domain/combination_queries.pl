:- module(combination_queries, [
    registrar_combinaciones/1,
    combinacion/3,
    curso_en_combinacion/2,
    cursos_registrados/1,
    combinaciones_con_curso/2,
    frecuencia_cursos/1
]).

:- use_module(library(aggregate)).
:- use_module(library(apply)).
:- use_module(library(lists)).

:- dynamic combinacion/3.


% =========================================================
% Registro de combinaciones (KANE3-39)
% =========================================================

% registrar_combinaciones(+Lista)
%
% Reemplaza los hechos combinacion/3 por los de la lista.
% assertz se usa solo para cargar datos de entrada (Contrato §46).
registrar_combinaciones(Combinaciones) :-
    retractall(combinacion(_, _, _)),
    forall(member(Comb, Combinaciones), registrar_una(Comb)).

registrar_una(combinacion(Id, Cursos, CreditosTotales)) :-
    assertz(combinacion(Id, Cursos, CreditosTotales)).


% =========================================================
% Predicado multimodo (KANE3-39)
% =========================================================

% curso_en_combinacion(?Id, ?Curso)
%
% Modo 1: Id conocido -> enumera los cursos de esa combinacion.
% Modo 2: Curso parcialmente conocido -> encuentra las
%         combinaciones que lo contienen y unifica sus atributos.
curso_en_combinacion(Id, Curso) :-
    combinacion(Id, Cursos, _),
    member(Curso, Cursos).


% =========================================================
% Resumen de cursos (KANE3-43)
% =========================================================
%
% Uso real del predicado multimodo: main.pl imprime, al final
% de la ejecucion, en cuantas combinaciones aparece cada curso.

% cursos_registrados(-Codigos)
%
% Codigos distintos de todos los cursos registrados, ordenados.
% Usa curso_en_combinacion/2 con Id libre y el curso
% parcialmente conocido (solo se pide el codigo).
% Sin combinaciones registradas -> [].
cursos_registrados(Codigos) :-
    (   setof(Codigo, curso_registrado(Codigo), Codigos)
    ->  true
    ;   Codigos = []
    ).

curso_registrado(Codigo) :-
    curso_en_combinacion(_, curso(Codigo, _, _, _, _)).


% combinaciones_con_curso(+Codigo, -Cantidad)
%
% Cantidad de combinaciones que incluyen el curso Codigo.
% Usa curso_en_combinacion/2 en modo 2: el curso esta
% parcialmente conocido (codigo ligado) y el Id es la incognita.
combinaciones_con_curso(Codigo, Cantidad) :-
    aggregate_all(
        count,
        curso_en_combinacion(_, curso(Codigo, _, _, _, _)),
        Cantidad
    ).


% frecuencia_cursos(-Pares)
%
% Pares = [Codigo-Cantidad, ...] para cada curso registrado,
% en orden de codigo.
frecuencia_cursos(Pares) :-
    cursos_registrados(Codigos),
    maplist(par_frecuencia, Codigos, Pares).

par_frecuencia(Codigo, Codigo-Cantidad) :-
    combinaciones_con_curso(Codigo, Cantidad).
