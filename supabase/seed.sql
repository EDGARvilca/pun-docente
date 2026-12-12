-- =====================================================================
-- Datos semilla de la beta.
-- * El catálogo de la PUN se basa en resúmenes de la RVM N.° 195-2026-MINEDU:
--   CONFIRMAR con el texto oficial antes de abrir la beta.
-- * Las preguntas son EJEMPLOS ORIGINALES para probar la app. Un docente
--   revisor debe validarlas o reemplazarlas antes de que las vean usuarios.
-- =====================================================================

insert into public.programs (id, slug, name, description, max_score, pass_score, default_exam_date)
values ('00000000-0000-4000-8000-000000000001', 'pun-2026-2027',
        'Prueba Nacional · Nombramiento docente 2026-2027',
        'Concurso de ingreso a la Carrera Pública Magisterial (RVM N.° 195-2026-MINEDU).',
        200, 140, '2027-08-01')
on conflict (slug) do nothing;

insert into public.program_sections (id, program_id, slug, name, scope, question_count, points_per_question, ord) values
  ('00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000000001', 'habilidades-generales',
   'Habilidades generales', 'common', 25, 2, 1),
  ('00000000-0000-4000-8000-000000000102', '00000000-0000-4000-8000-000000000001', 'conocimientos',
   'Conocimientos pedagógicos, curriculares y disciplinares', 'specialty', 50, 3, 2)
on conflict do nothing;

insert into public.specialties (id, program_id, slug, name, level, is_active) values
  ('00000000-0000-4000-8000-000000000201', '00000000-0000-4000-8000-000000000001', 'ebr-primaria', 'Primaria', 'EBR Primaria', false),
  ('00000000-0000-4000-8000-000000000202', '00000000-0000-4000-8000-000000000001', 'ebr-sec-matematica', 'Secundaria · Matemática', 'EBR Secundaria', false),
  ('00000000-0000-4000-8000-000000000203', '00000000-0000-4000-8000-000000000001', 'ebr-inicial', 'Inicial', 'EBR Inicial', false),
  ('00000000-0000-4000-8000-000000000204', '00000000-0000-4000-8000-000000000001', 'ebr-sec-comunicacion', 'Secundaria · Comunicación', 'EBR Secundaria', false),
  ('00000000-0000-4000-8000-000000000205', '00000000-0000-4000-8000-000000000001', 'ebr-sec-cyt', 'Secundaria · Ciencia y Tecnología', 'EBR Secundaria', true),
  ('00000000-0000-4000-8000-000000000206', '00000000-0000-4000-8000-000000000001', 'ebr-sec-ccss', 'Secundaria · Ciencias Sociales', 'EBR Secundaria', false),
  ('00000000-0000-4000-8000-000000000207', '00000000-0000-4000-8000-000000000001', 'ebr-sec-edfisica', 'Secundaria · Educación Física', 'EBR Secundaria', false)
on conflict do nothing;

insert into public.topics (id, program_id, section_id, specialty_id, name, weight, ord) values
  ('00000000-0000-4000-8000-000000000301', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000101', null, 'Comprensión lectora', 3, 1),
  ('00000000-0000-4000-8000-000000000302', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000101', null, 'Razonamiento lógico', 2, 2),
  ('00000000-0000-4000-8000-000000000303', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000102', null, 'Evaluación formativa y retroalimentación', 2, 1),
  ('00000000-0000-4000-8000-000000000304', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000102', null, 'Currículo Nacional: competencias y enfoques', 2, 2),
  ('00000000-0000-4000-8000-000000000305', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000102', null, 'Convivencia y gestión del aula', 1, 3),
  ('00000000-0000-4000-8000-000000000306', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000102', '00000000-0000-4000-8000-000000000201', 'Didáctica de las áreas de Primaria', 3, 4),
  ('00000000-0000-4000-8000-000000000307', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000102', '00000000-0000-4000-8000-000000000202', 'Didáctica de la Matemática', 3, 5),
  ('00000000-0000-4000-8000-000000000308', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000102', '00000000-0000-4000-8000-000000000205', 'Ecosistemas, ambiente y sostenibilidad', 2, 9),
  ('00000000-0000-4000-8000-000000000309', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000102', '00000000-0000-4000-8000-000000000205', 'Indagación científica', 3, 6),
  ('00000000-0000-4000-8000-000000000310', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000102', '00000000-0000-4000-8000-000000000205', 'Seres vivos, cuerpo humano y salud', 3, 7),
  ('00000000-0000-4000-8000-000000000311', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000102', '00000000-0000-4000-8000-000000000205', 'Materia, energía y fuerzas', 3, 8)
on conflict do nothing;

insert into public.sources (id, title, publisher, url, license_note) values
  ('00000000-0000-4000-8000-000000000401', 'Currículo Nacional de la Educación Básica (2016)', 'MINEDU',
   'https://www.minedu.gob.pe/curriculo/', 'Documento oficial público; se cita, no se reproduce íntegro.'),
  ('00000000-0000-4000-8000-000000000402', 'Marco de Buen Desempeño Docente', 'MINEDU',
   'https://www.minedu.gob.pe/', 'Documento oficial público; se cita, no se reproduce íntegro.'),
  ('00000000-0000-4000-8000-000000000403', 'Prueba Nacional 2022 · Concurso de Ingreso a la CPM', 'MINEDU',
   'https://evaluaciondocente.perueduca.pe/nombramiento2022/nombramientoinstrumentos/', 'Instrumento oficial publicado por el MINEDU; se cita la forma y el número de pregunta.')
on conflict do nothing;

-- Preguntas de ejemplo ------------------------------------------------
do $$
declare
  v_prog uuid := '00000000-0000-4000-8000-000000000001';
  v_hg uuid := '00000000-0000-4000-8000-000000000101';
  v_con uuid := '00000000-0000-4000-8000-000000000102';
  v_item uuid;
  r record;
begin
  if exists (select 1 from public.items where program_id = v_prog) then return; end if;

  for r in select * from (values
    -- section, specialty, topic, source, context, stem, A, A_exp, B, B_exp, C, C_exp, correct
    (v_hg, null::uuid, '00000000-0000-4000-8000-000000000301'::uuid, null::uuid,
     'En muchas escuelas rurales, la biblioteca de aula es el único lugar donde los niños encuentran libros. Por eso, más que la cantidad de títulos, importa que los textos estén al alcance de los estudiantes, que se renueven y que el docente los use a diario con propósitos claros. Una biblioteca cerrada con llave, aunque esté llena, no forma lectores.',
     '¿Cuál es la idea principal del texto?',
     'Las escuelas rurales necesitan más libros que las urbanas.', 'El texto no compara escuelas rurales con urbanas; es un detalle inventado.',
     'Una biblioteca de aula forma lectores cuando sus libros se usan y están al alcance de los estudiantes.', 'Correcta: resume la tesis y el ejemplo de la biblioteca cerrada la refuerza.',
     'Los docentes deben cerrar la biblioteca para cuidar los libros.', 'Contradice el texto, que critica la biblioteca cerrada con llave.',
     'B'),
    (v_hg, null, '00000000-0000-4000-8000-000000000301', null,
     'Al terminar la jornada, la profesora Elena revisó los cuadernos y notó que casi todos habían resuelto bien los ejercicios de la pizarra, pero fallaban cuando el problema aparecía en un contexto distinto. Al día siguiente, cambió su planificación.',
     'Del texto se puede inferir que la profesora Elena',
     'decidió plantear problemas en contextos variados para que los estudiantes transfieran lo aprendido.', 'Correcta: es la inferencia que se desprende del problema detectado y del cambio de planificación.',
     'dejó de usar la pizarra porque no le servía para enseñar.', 'El texto no dice que la pizarra fuera el problema; generaliza sin base.',
     'calificó con nota baja a los estudiantes que fallaron.', 'Nada en el texto menciona calificaciones; confunde revisar con calificar.',
     'A'),
    (v_hg, null, '00000000-0000-4000-8000-000000000302', null, null,
     '¿Qué número continúa la serie? 2, 6, 12, 20, 30, …',
     '40', 'Suma 10 al último término, pero las diferencias crecen de 2 en 2 (4, 6, 8, 10, 12).',
     '42', 'Correcta: las diferencias son 4, 6, 8, 10 y luego 12; 30 + 12 = 42 (también n × (n + 1)).',
     '36', 'Repite la diferencia anterior incorrectamente.',
     'B'),
    (v_hg, null, '00000000-0000-4000-8000-000000000302', null, null,
     'Todos los docentes de la I. E. "San Martín" usan portafolio. Rosa no usa portafolio. Por lo tanto:',
     'Rosa es docente de otra institución educativa.', 'No se puede afirmar: solo sabemos que no es docente de esa I. E.; podría no ser docente.',
     'Rosa no es docente de la I. E. "San Martín".', 'Correcta: si lo fuera, usaría portafolio (modus tollens).',
     'Rosa usará portafolio el próximo año.', 'No se deduce nada sobre el futuro.',
     'B'),
    (v_hg, null, '00000000-0000-4000-8000-000000000302', null, null,
     'En un aula de 40 estudiantes, el 30% participa en el club de lectura. ¿Cuántos estudiantes NO participan?',
     '12', 'Son los que sí participan (30% de 40).',
     '28', 'Correcta: 40 − 12 = 28.',
     '30', 'Confunde el porcentaje con la cantidad.',
     'B'),
    (v_con, null, '00000000-0000-4000-8000-000000000303', '00000000-0000-4000-8000-000000000401',
     'En una sesión de 4.° grado, el docente observa que varios estudiantes representan 3/4 dibujando tres partes de distinto tamaño en un círculo.',
     'Desde el enfoque de evaluación formativa, ¿qué acción es la más pertinente?',
     'Registrar una nota baja en el registro auxiliar para que los estudiantes se esfuercen más.', 'Calificar no es lo mismo que evaluar formativamente: no ayuda a superar el error.',
     'Plantear preguntas y una retroalimentación descriptiva que los lleve a notar que las partes deben ser iguales, y ajustar la actividad.', 'Correcta: usa la evidencia para retroalimentar y regular la enseñanza.',
     'Repetir la explicación del concepto de fracción a toda el aula, de la misma manera.', 'Repite la enseñanza sin usar la evidencia del error ni involucrar al estudiante.',
     'B'),
    (v_con, null, '00000000-0000-4000-8000-000000000303', null,
     'Lucía resuelve un problema y obtiene un resultado incorrecto. La docente se acerca y le dice: "Explícame cómo llegaste a ese resultado. ¿Qué pasó en este paso?". Lucía revisa y encuentra su error.',
     '¿Qué tipo de retroalimentación brindó la docente?',
     'Retroalimentación elemental, porque solo señaló que la respuesta estaba mal.', 'La docente no se limitó a decir correcto o incorrecto.',
     'Retroalimentación descriptiva, porque le explicó en detalle la respuesta correcta.', 'La docente no dio la respuesta: fue Lucía quien encontró el error.',
     'Retroalimentación por descubrimiento o reflexión, porque la guió con preguntas para que ella identifique su error.', 'Correcta: guiar con preguntas para que el estudiante descubra el error es el nivel más alto de retroalimentación.',
     'C'),
    (v_con, null, '00000000-0000-4000-8000-000000000304', '00000000-0000-4000-8000-000000000401', null,
     'Según el Currículo Nacional, ¿cuál de estas situaciones evidencia mejor el desarrollo de una competencia?',
     'El estudiante recita de memoria la definición de ecosistema.', 'Es un conocimiento aislado, sin movilización en una situación.',
     'El estudiante combina lo que sabe sobre ecosistemas para proponer una acción que reduzca la contaminación del río de su comunidad.', 'Correcta: combina capacidades para actuar con pertinencia en una situación real.',
     'El estudiante completa correctamente un cuestionario de opción múltiple sobre ecosistemas.', 'Muestra conocimiento, pero no actuación en una situación auténtica.',
     'B'),
    (v_con, null, '00000000-0000-4000-8000-000000000304', '00000000-0000-4000-8000-000000000401',
     'Mario llegó al aula desde una comunidad de Apurímac y habla quechua en casa. Algunos compañeros se ríen cuando habla.',
     '¿Qué acción del docente es coherente con el enfoque intercultural?',
     'Pedir a Mario que solo hable castellano en el aula para evitar burlas.', 'Niega la lengua materna del estudiante; va contra el enfoque.',
     'Generar espacios donde Mario comparta palabras y saberes de su comunidad y reflexionar con el grupo sobre el respeto a la diversidad.', 'Correcta: valora la diversidad y promueve el diálogo intercultural.',
     'No intervenir, porque es un conflicto entre estudiantes que deben resolver solos.', 'Omitir la intervención permite la discriminación.',
     'B'),
    (v_con, null, '00000000-0000-4000-8000-000000000305', null,
     'Durante el recreo, dos estudiantes discuten fuertemente por el uso de la pelota. Al volver al aula siguen molestos.',
     '¿Cuál es la actuación más pertinente del docente para promover la convivencia?',
     'Sancionarlos frente a todos para que el resto aprenda.', 'La exposición pública humilla y no resuelve el conflicto.',
     'Facilitar un diálogo entre ambos para que expresen lo que sienten y acuerden una solución, y luego revisar con el aula las normas de convivencia.', 'Correcta: usa el conflicto como oportunidad de aprendizaje y fortalece las normas.',
     'Ignorar el problema para no perder tiempo de la sesión.', 'El conflicto no atendido afecta el clima del aula.',
     'B'),
    (v_con, '00000000-0000-4000-8000-000000000201'::uuid, '00000000-0000-4000-8000-000000000306', null,
     'Antes de leer el cuento "El zorro y el cóndor" con su aula de 3.er grado, la docente muestra el título y la ilustración de la portada.',
     '¿Qué estrategia es más pertinente en este momento de la lectura?',
     'Pedir que hagan predicciones sobre el contenido a partir del título y la imagen, y activar lo que saben de esos animales.', 'Correcta: antes de leer se activan saberes previos y se formulan hipótesis.',
     'Pedir que copien el cuento en su cuaderno.', 'Copiar no desarrolla la comprensión lectora.',
     'Tomar un examen escrito sobre los personajes.', 'Aún no han leído el texto; no corresponde evaluar comprensión.',
     'A'),
    (v_con, '00000000-0000-4000-8000-000000000202'::uuid, '00000000-0000-4000-8000-000000000307', '00000000-0000-4000-8000-000000000401',
     'Un docente de 2.° de secundaria inicia la unidad de funciones lineales.',
     'Según el enfoque de resolución de problemas, ¿cuál es el inicio más pertinente?',
     'Dictar la definición de función lineal y luego resolver ejercicios de aplicación directa.', 'Parte de la definición; el enfoque propone partir de situaciones significativas.',
     'Plantear una situación significativa, como comparar tarifas de dos empresas de mototaxi, para que los estudiantes exploren la relación entre variables.', 'Correcta: parte de un problema del contexto que da sentido a la noción matemática.',
     'Pedir que memoricen la fórmula y = mx + b para el examen.', 'La memorización aislada no desarrolla la competencia.',
     'B')
  ) as t(sec, spec, topic, src, ctx, stem, a, ae, b, be, c, ce, ok)
  loop
    insert into public.items (program_id, section_id, specialty_id, topic_id, source_id, source_ref, context, stem, status, published_at)
    values (v_prog, r.sec, r.spec, r.topic, r.src, case when r.src is not null then 'Ejemplo: verificar cita exacta' end,
            r.ctx, r.stem, 'published', now())
    returning id into v_item;
    insert into public.item_options (item_id, label, body, is_correct, explanation) values
      (v_item, 'A', r.a, r.ok = 'A', r.ae),
      (v_item, 'B', r.b, r.ok = 'B', r.be),
      (v_item, 'C', r.c, r.ok = 'C', r.ce);
  end loop;
end $$;
