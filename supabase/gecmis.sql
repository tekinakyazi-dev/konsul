-- =========================================================
-- KONSÜL - Değişiklik geçmişi ve geri alma (yöneticiler için)
-- Supabase > konsul projesi > SQL Editor'e yapıştırıp bir kez "Run" deyin.
-- Birden fazla kez çalıştırılabilir.
-- =========================================================

-- Yöneticiler geçmişi okuyabilsin
drop policy if exists hist_admin_read on public.consultant_history;
create policy hist_admin_read on public.consultant_history
  for select to authenticated using (public.is_admin());

create index if not exists consultant_history_at_idx on public.consultant_history (at desc);

-- Bir değişikliği geri al:
--   silinen kayıt  -> geri eklenir
--   düzenlenen     -> eski haline döner
--   eklenen        -> silinir
create or replace function public.restore_consultant(history_id bigint)
returns text language plpgsql security definer set search_path = public as $$
declare h public.consultant_history;
begin
  if not public.is_admin() then raise exception 'Bu işlem için yönetici olmalısınız'; end if;
  select * into h from public.consultant_history where id = history_id;
  if h.id is null then raise exception 'Kayıt bulunamadı'; end if;

  if h.action = 'DELETE' then
    if not exists (select 1 from public.departments where id = (h.old_row->>'department_id')::uuid) then
      raise exception 'Bölüm artık yok, kayıt geri eklenemez';
    end if;
    insert into public.consultants
      select * from jsonb_populate_record(null::public.consultants, h.old_row)
    on conflict (id) do nothing;
    return 'Silinen kayıt geri eklendi';
  elsif h.action = 'UPDATE' then
    update public.consultants c set
      department_id = (h.old_row->>'department_id')::uuid,
      name = h.old_row->>'name',
      title = h.old_row->>'title',
      phone = h.old_row->>'phone',
      extension = h.old_row->>'extension',
      shift_date = (h.old_row->>'shift_date')::date,
      shift_type = h.old_row->>'shift_type',
      note = h.old_row->>'note'
    where c.id = (h.old_row->>'id')::uuid;
    if not found then raise exception 'Kayıt sonradan silinmiş; önce silme işlemini geri alın'; end if;
    return 'Kayıt eski haline döndürüldü';
  elsif h.action = 'INSERT' then
    delete from public.consultants where id = (h.new_row->>'id')::uuid;
    return 'Eklenen kayıt kaldırıldı';
  end if;
  return 'Bilinmeyen işlem';
end $$;
revoke execute on function public.restore_consultant(bigint) from public, anon;
grant execute on function public.restore_consultant(bigint) to authenticated;
