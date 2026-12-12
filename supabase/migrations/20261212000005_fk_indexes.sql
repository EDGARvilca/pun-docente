-- Índices para claves foráneas (recomendación del asesor de rendimiento de Supabase)
create index if not exists attempts_item_id_idx on public.attempts (item_id);
create index if not exists attempts_option_id_idx on public.attempts (option_id);
create index if not exists enrollments_program_id_idx on public.enrollments (program_id);
create index if not exists enrollments_specialty_id_idx on public.enrollments (specialty_id);
create index if not exists invitation_redemptions_user_id_idx on public.invitation_redemptions (user_id);
create index if not exists invitations_created_by_idx on public.invitations (created_by);
create index if not exists item_reviews_item_id_idx on public.item_reviews (item_id);
create index if not exists items_created_by_idx on public.items (created_by);
create index if not exists items_reviewed_by_idx on public.items (reviewed_by);
create index if not exists items_section_id_idx on public.items (section_id);
create index if not exists items_source_id_idx on public.items (source_id);
create index if not exists items_topic_id_idx on public.items (topic_id);
create index if not exists study_sessions_enrollment_id_idx on public.study_sessions (enrollment_id);
create index if not exists topics_parent_id_idx on public.topics (parent_id);
create index if not exists topics_program_id_idx on public.topics (program_id);
create index if not exists tutor_messages_item_id_idx on public.tutor_messages (item_id);
