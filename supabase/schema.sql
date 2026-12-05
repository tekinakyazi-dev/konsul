-- =========================================================
-- KONSÜL - Supabase veritabanı şeması
-- Supabase > SQL Editor'e yapıştırıp bir kez "Run" deyin.
-- =========================================================

create extension if not exists "pgcrypto";

-- ---------- Bölümler ----------
create table if not exists public.departments (
  id          uuid primary key default gen_random_uuid(),
  name        text not null unique,
  category    text not null default 'Dahili' check (category in ('Dahili','Cerrahi','Destek')),
  sort        int  not null default 500,
  created_at  timestamptz not null default now()
);

-- ---------- Nöbetçi konsültanlar ----------
create table if not exists public.consultants (
  id             uuid primary key default gen_random_uuid(),
  department_id  uuid not null references public.departments(id) on delete cascade,
  name           text not null check (char_length(name) between 3 and 80),
  title          text not null default 'Asistan Dr.',
  phone          text not null default '' check (char_length(phone) <= 25),
  extension      text not null default '' check (char_length(extension) <= 15),
  shift_date     date not null default current_date,
  shift_type     text not null default '24 Saat',
  note           text not null default '' check (char_length(note) <= 300),
  updated_by     text not null default '' check (char_length(updated_by) <= 60),
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now()
);
create index if not exists consultants_date_idx on public.consultants (shift_date, department_id);

-- updated_at otomatik
create or replace function public.touch_updated_at() returns trigger language plpgsql as $$
begin new.updated_at := now(); return new; end $$;
drop trigger if exists trg_touch on public.consultants;
create trigger trg_touch before update on public.consultants
  for each row execute function public.touch_updated_at();

-- ---------- Değişiklik geçmişi (yanlış silme/düzenleme geri alınabilsin) ----------
create table if not exists public.consultant_history (
  id      bigserial primary key,
  action  text not null,
  old_row jsonb,
  new_row jsonb,
  at      timestamptz not null default now()
);
create or replace function public.log_consultant() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.consultant_history(action, old_row, new_row)
  values (tg_op,
          case when tg_op in ('UPDATE','DELETE') then to_jsonb(old) end,
          case when tg_op in ('INSERT','UPDATE') then to_jsonb(new) end);
  return coalesce(new, old);
end $$;
drop trigger if exists trg_log on public.consultants;
create trigger trg_log after insert or update or delete on public.consultants
  for each row execute function public.log_consultant();

-- ---------- Erişim kuralları: herkes görür, herkes ekler/düzenler ----------
alter table public.departments        enable row level security;
alter table public.consultants        enable row level security;
alter table public.consultant_history enable row level security;

drop policy if exists dep_read on public.departments;
drop policy if exists dep_add  on public.departments;
create policy dep_read on public.departments for select using (true);
create policy dep_add  on public.departments for insert with check (char_length(name) between 3 and 80);
-- bölüm silme/düzenleme yalnızca Supabase panelinden (yanlışlıkla bölüm kaybolmasın)

drop policy if exists con_read on public.consultants;
drop policy if exists con_add  on public.consultants;
drop policy if exists con_upd  on public.consultants;
drop policy if exists con_del  on public.consultants;
create policy con_read on public.consultants for select using (true);
create policy con_add  on public.consultants for insert with check (true);
create policy con_upd  on public.consultants for update using (true) with check (true);
create policy con_del  on public.consultants for delete using (true);
-- geçmiş tablosu uygulamadan okunmaz; panelden bakılır.

-- ---------- Canlı güncelleme (Realtime) ----------
alter table public.consultants replica identity full;
alter table public.departments replica identity full;
do $$ begin
  alter publication supabase_realtime add table public.departments;
exception when duplicate_object then null; end $$;
do $$ begin
  alter publication supabase_realtime add table public.consultants;
exception when duplicate_object then null; end $$;

-- ---------- Başlangıç bölüm listesi ----------
insert into public.departments (name, category, sort) values
-- DAHİLİ
('Acil Tıp','Dahili',10),
('İç Hastalıkları (Genel Dahiliye)','Dahili',20),
('Endokrinoloji ve Metabolizma','Dahili',21),
('Gastroenteroloji','Dahili',22),
('Hematoloji','Dahili',23),
('Nefroloji','Dahili',24),
('Romatoloji','Dahili',25),
('Tıbbi Onkoloji','Dahili',26),
('Geriatri','Dahili',27),
('İmmünoloji ve Alerji Hastalıkları','Dahili',28),
('Dahiliye Yoğun Bakım','Dahili',29),
('Kardiyoloji','Dahili',30),
('Göğüs Hastalıkları','Dahili',40),
('Nöroloji','Dahili',50),
('Enfeksiyon Hastalıkları ve Klinik Mikrobiyoloji','Dahili',60),
('Deri ve Zührevi Hastalıkları (Dermatoloji)','Dahili',70),
('Ruh Sağlığı ve Hastalıkları (Psikiyatri)','Dahili',80),
('Fiziksel Tıp ve Rehabilitasyon','Dahili',90),
('Aile Hekimliği','Dahili',95),
('Çocuk Sağlığı ve Hastalıkları (Genel Pediatri)','Dahili',100),
('Çocuk Acil','Dahili',101),
('Yenidoğan (Neonatoloji)','Dahili',102),
('Çocuk Yoğun Bakım','Dahili',103),
('Çocuk Kardiyolojisi','Dahili',104),
('Çocuk Nefrolojisi','Dahili',105),
('Çocuk Gastroenterolojisi, Hepatolojisi ve Beslenme','Dahili',106),
('Çocuk Nörolojisi','Dahili',107),
('Çocuk Hematolojisi ve Onkolojisi','Dahili',108),
('Çocuk Endokrinolojisi','Dahili',109),
('Çocuk Enfeksiyon Hastalıkları','Dahili',110),
('Çocuk Göğüs Hastalıkları','Dahili',111),
('Çocuk Alerji ve İmmünolojisi','Dahili',112),
('Çocuk Romatolojisi','Dahili',113),
('Çocuk Metabolizma Hastalıkları','Dahili',114),
('Çocuk ve Ergen Ruh Sağlığı ve Hastalıkları','Dahili',115),
('Radyoloji','Dahili',120),
('Girişimsel Radyoloji','Dahili',121),
('Nükleer Tıp','Dahili',130),
('Radyasyon Onkolojisi','Dahili',140),
('Tıbbi Genetik','Dahili',150),
('Palyatif Bakım','Dahili',160),
-- CERRAHİ
('Anesteziyoloji ve Reanimasyon','Cerrahi',200),
('Anestezi / Reanimasyon Yoğun Bakım','Cerrahi',201),
('Algoloji (Ağrı)','Cerrahi',202),
('Genel Cerrahi','Cerrahi',210),
('Cerrahi Onkoloji','Cerrahi',211),
('Gastroenteroloji Cerrahisi','Cerrahi',212),
('Beyin ve Sinir Cerrahisi','Cerrahi',220),
('Ortopedi ve Travmatoloji','Cerrahi',230),
('El Cerrahisi','Cerrahi',231),
('Kalp ve Damar Cerrahisi','Cerrahi',240),
('Göğüs Cerrahisi','Cerrahi',250),
('Plastik, Rekonstrüktif ve Estetik Cerrahi','Cerrahi',260),
('Üroloji','Cerrahi',270),
('Çocuk Cerrahisi','Cerrahi',280),
('Çocuk Ürolojisi','Cerrahi',281),
('Kadın Hastalıkları ve Doğum','Cerrahi',290),
('Perinatoloji','Cerrahi',291),
('Jinekolojik Onkoloji','Cerrahi',292),
('Kulak Burun Boğaz','Cerrahi',300),
('Göz Hastalıkları','Cerrahi',310),
('Ağız, Diş ve Çene Cerrahisi','Cerrahi',320),
-- DESTEK / LABORATUVAR
('Tıbbi Biyokimya (Laboratuvar)','Destek',400),
('Tıbbi Mikrobiyoloji (Laboratuvar)','Destek',410),
('Tıbbi Patoloji','Destek',420),
('Kan Merkezi / Transfüzyon','Destek',430),
('Adli Tıp','Destek',440),
('Enfeksiyon Kontrol Komitesi','Destek',450),
('Diyetisyen / Klinik Beslenme','Destek',460),
('Sosyal Hizmet','Destek',470)
on conflict (name) do nothing;

-- ---------- Ana bilim dalı / yan dal ilişkisi ----------
alter table public.departments add column if not exists parent_id uuid references public.departments(id) on delete set null;
create index if not exists departments_parent_idx on public.departments (parent_id);
-- (Yan dal eşleştirmeleri ve hesap/onay sistemi Supabase'de uygulanmış migration'larda:
--  department_hierarchy, accounts_and_approval. Supabase → Database → Migrations.)
