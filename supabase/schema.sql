-- =====================================================================
-- CƠ SỞ DỮ LIỆU SUPABASE CHO ỨNG DỤNG HỘI THÁNH "LỜI SỐNG" (GIAI ĐOẠN 4)
-- Tối giản · Bảo mật Row Level Security (mỗi nhóm chỉ thấy dữ liệu nhóm mình)
-- =====================================================================

create extension if not exists "pgcrypto";

-- 1. Hồ sơ người dùng & vai trò
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null,
  email text,
  role text not null default 'member'
    check (role in ('member', 'leader', 'admin')),
  created_at timestamptz not null default now()
);

-- 2. Nhóm nhỏ
create table if not exists public.groups (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  schedule text not null default '',
  location text not null default '',
  created_at timestamptz not null default now()
);

-- 3. Thành viên thuộc nhóm (nền tảng để cô lập dữ liệu từng nhóm)
create table if not exists public.group_members (
  group_id uuid not null references public.groups(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  group_role text not null default 'member'
    check (group_role in ('member', 'leader')),
  joined_at timestamptz not null default now(),
  primary key (group_id, user_id)
);

-- 4. Bài học / tài liệu theo tuần của từng nhóm
create table if not exists public.lessons (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references public.groups(id) on delete cascade,
  title text not null,
  subtitle text,
  reading_minutes int not null default 15,
  video_url text,
  published_at timestamptz not null default now()
);

-- 5. Chủ đề thảo luận (có thể kèm trích dẫn từ sách đang đọc)
create table if not exists public.discussions (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references public.groups(id) on delete cascade,
  lesson_id uuid references public.lessons(id) on delete set null,
  author_id uuid not null references public.profiles(id) on delete cascade,
  content text not null,
  book_excerpt text,
  book_source_label text,
  created_at timestamptz not null default now()
);

-- 6. Trả lời bình luận theo luồng
create table if not exists public.discussion_replies (
  id uuid primary key default gen_random_uuid(),
  discussion_id uuid not null references public.discussions(id) on delete cascade,
  author_id uuid not null references public.profiles(id) on delete cascade,
  content text not null,
  created_at timestamptz not null default now()
);

-- 7. Lời cầu thay (hỗ trợ ẩn danh & đánh dấu đã nhậm lời)
create table if not exists public.prayers (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references public.groups(id) on delete cascade,
  author_id uuid not null references public.profiles(id) on delete cascade,
  content text not null,
  is_anonymous boolean not null default false,
  is_answered boolean not null default false,
  created_at timestamptz not null default now()
);

-- 8. Danh sách người đã bấm "Tôi đã cầu nguyện" (mỗi người tính 1 lần)
create table if not exists public.prayer_agreements (
  prayer_id uuid not null references public.prayers(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (prayer_id, user_id)
);

-- =====================================================================
-- HÀM KIỂM TRA QUYỀN (dùng trong Row Level Security)
-- =====================================================================

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'admin'
  );
$$;

create or replace function public.is_group_member(target_group_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.is_admin() or exists (
    select 1 from public.group_members
    where group_id = target_group_id and user_id = auth.uid()
  );
$$;

create or replace function public.is_group_leader(target_group_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.is_admin() or exists (
    select 1 from public.group_members
    where group_id = target_group_id
      and user_id = auth.uid()
      and group_role = 'leader'
  );
$$;

-- =====================================================================
-- BẬT ROW LEVEL SECURITY (RLS) CHO TOÀN BỘ BẢNG
-- =====================================================================

alter table public.profiles enable row level security;
alter table public.groups enable row level security;
alter table public.group_members enable row level security;
alter table public.lessons enable row level security;
alter table public.discussions enable row level security;
alter table public.discussion_replies enable row level security;
alter table public.prayers enable row level security;
alter table public.prayer_agreements enable row level security;

-- profiles
create policy "profiles_select_self_or_admin"
  on public.profiles for select
  using (id = auth.uid() or public.is_admin());

create policy "profiles_update_self"
  on public.profiles for update
  using (id = auth.uid())
  with check (id = auth.uid() and role = (select role from public.profiles where id = auth.uid()));

-- groups: chỉ thấy nhóm mình tham gia (hoặc admin)
create policy "groups_select_member_only"
  on public.groups for select
  using (public.is_group_member(id));

create policy "groups_manage_admin_only"
  on public.groups for all
  using (public.is_admin())
  with check (public.is_admin());

-- group_members
create policy "group_members_select_same_group"
  on public.group_members for select
  using (public.is_group_member(group_id));

create policy "group_members_manage_leader_or_admin"
  on public.group_members for all
  using (public.is_group_leader(group_id))
  with check (public.is_group_leader(group_id));

-- lessons
create policy "lessons_select_member_only"
  on public.lessons for select
  using (public.is_group_member(group_id));

create policy "lessons_manage_leader_or_admin"
  on public.lessons for all
  using (public.is_group_leader(group_id))
  with check (public.is_group_leader(group_id));

-- discussions
create policy "discussions_select_member_only"
  on public.discussions for select
  using (public.is_group_member(group_id));

create policy "discussions_insert_member_only"
  on public.discussions for insert
  with check (public.is_group_member(group_id) and author_id = auth.uid());

create policy "discussions_delete_owner_or_leader"
  on public.discussions for delete
  using (author_id = auth.uid() or public.is_group_leader(group_id));

-- discussion_replies
create policy "replies_select_member_only"
  on public.discussion_replies for select
  using (
    exists (
      select 1 from public.discussions d
      where d.id = discussion_id and public.is_group_member(d.group_id)
    )
  );

create policy "replies_insert_member_only"
  on public.discussion_replies for insert
  with check (
    author_id = auth.uid() and exists (
      select 1 from public.discussions d
      where d.id = discussion_id and public.is_group_member(d.group_id)
    )
  );

-- prayers
create policy "prayers_select_member_only"
  on public.prayers for select
  using (public.is_group_member(group_id));

create policy "prayers_insert_member_only"
  on public.prayers for insert
  with check (public.is_group_member(group_id) and author_id = auth.uid());

create policy "prayers_update_owner_or_leader"
  on public.prayers for update
  using (author_id = auth.uid() or public.is_group_leader(group_id));

-- prayer_agreements
create policy "agreements_select_member_only"
  on public.prayer_agreements for select
  using (
    exists (
      select 1 from public.prayers p
      where p.id = prayer_id and public.is_group_member(p.group_id)
    )
  );

create policy "agreements_insert_self"
  on public.prayer_agreements for insert
  with check (
    user_id = auth.uid() and exists (
      select 1 from public.prayers p
      where p.id = prayer_id and public.is_group_member(p.group_id)
    )
  );

create policy "agreements_delete_self"
  on public.prayer_agreements for delete
  using (user_id = auth.uid());
