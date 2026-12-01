-- =====================================================================
-- การกดใจจากแอป → รายงาน "ความสนใจ" ในเว็บแอดมินอัปเดตทันที
-- รันใน Supabase › SQL Editor ครั้งเดียว (รันซ้ำได้)
-- =====================================================================

-- กันกดใจซ้ำโครงการเดิม (ถ้ามีแถวซ้ำอยู่แล้ว จะลบตัวซ้ำออกก่อน)
delete from public.favorites a
 using public.favorites b
 where a.ctid < b.ctid
   and a.user_id = b.user_id
   and a.project_id = b.project_id;

do $$
begin
  if not exists (
    select 1 from pg_indexes
     where schemaname = 'public' and tablename = 'favorites'
       and indexdef ilike '%unique%(user_id, project_id)%'
  ) then
    create unique index if not exists favorites_user_project_key
      on public.favorites (user_id, project_id);
  end if;

  if not exists (
    select 1 from pg_publication_tables
     where pubname = 'supabase_realtime' and schemaname = 'public'
       and tablename = 'favorites'
  ) then
    alter publication supabase_realtime add table public.favorites;
  end if;
end $$;
