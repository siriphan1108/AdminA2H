-- =====================================================================
-- เปิด Realtime: แอปและเว็บแอดมินอัปเดตทันทีเมื่อโครงการเปลี่ยน
-- รันใน Supabase › SQL Editor ครั้งเดียว (รันซ้ำได้)
-- สิทธิ์การมองเห็นยังเป็นไปตาม RLS เดิม (ลูกค้าเห็นแค่โครงการ published)
-- =====================================================================
do $$
declare
  t text;
begin
  foreach t in array array['projects', 'project_units', 'project_images'] loop
    if not exists (
      select 1 from pg_publication_tables
       where pubname = 'supabase_realtime'
         and schemaname = 'public'
         and tablename = t
    ) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end $$;

-- เช็กผล: ควรเห็น 3 ตาราง
select tablename from pg_publication_tables
 where pubname = 'supabase_realtime' and schemaname = 'public';
