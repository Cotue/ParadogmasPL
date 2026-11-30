% =========================================================
% Politica academica — CEmestre Etapa 3
% =========================================================
% Solo hechos. Los codigos de curso van entre comillas simples
% ('CE1101'); sin comillas Prolog los lee como variables.
% Estos valores pueden modificarse sin cambiar las reglas.

% --- Porcentaje maximo de creditos por carrera (0..100) ---
% Cada porcentaje es un maximo independiente: no tienen que
% sumar 100. Se definen las 14 carreras de los planes IC e IE.
max_porcentaje_carrera(computadores, 60).
max_porcentaje_carrera(computacion, 60).
max_porcentaje_carrera(electronica, 60).
max_porcentaje_carrera(matematica, 60).
max_porcentaje_carrera(fisica, 40).
max_porcentaje_carrera(quimica, 40).
max_porcentaje_carrera(lenguaje, 40).
max_porcentaje_carrera(sociales, 40).
max_porcentaje_carrera(administracion, 30).
max_porcentaje_carrera(electromecanica, 40).
max_porcentaje_carrera(produccion_industrial, 30).
max_porcentaje_carrera(seguridad_laboral, 30).
max_porcentaje_carrera(materiales, 30).
% Los cursos SE tienen 0 creditos: su porcentaje nunca se
% supera, pero debe existir para la validacion de cobertura.
max_porcentaje_carrera(cultura_deporte, 100).

% --- Maximo de cursos por area (exactamente uno) ---
max_cursos_area(3).

% --- Pares incompatibles (un solo sentido; la regla es simetrica) ---
% Futbol I y Futbol sala: contenido deportivo equivalente.
% Ambos se ofrecen en los planes IC e IE.
incompatible('SE1221', 'SE1222').
% Apreciacion literaria y Apreciacion de cine: ambos cursos
% de apreciacion artistica con enfoque analitico similar.
incompatible('SE1106', 'SE1107').
