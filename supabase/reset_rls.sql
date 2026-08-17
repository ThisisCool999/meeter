-- Meeter — reset group Row-Level Security (helper functions + policies).
-- Safe to run multiple times. Run the WHOLE file in the Supabase SQL editor.
-- (Open this file in Xcode/any editor, Select All, Copy, paste into Supabase.)

-- 1) Helper functions ---------------------------------------------------------

create or replace function is_group_member(gid uuid)
returns boolean
language sql security definer set search_path = public as $$
  select exists (
    select 1 from group_members m
    where m.group_id = gid and m.user_id = auth.uid() and m.role <> 'pending'
  );
$$;

create or replace function is_group_owner(gid uuid)
returns boolean
language sql security definer set search_path = public as $$
  select exists (
    select 1 from groups g
    where g.id = gid and g.owner_id = auth.uid()
  );
$$;

create or replace function is_pending_member(gid uuid)
returns boolean
language sql security definer set search_path = public as $$
  select exists (
    select 1 from group_members m
    where m.group_id = gid and m.user_id = auth.uid() and m.role = 'pending'
  );
$$;

create or replace function my_email()
returns text
language sql security definer set search_path = public as $$
  select email from auth.users where id = auth.uid();
$$;

create or replace function has_invite(gid uuid)
returns boolean
language sql security definer set search_path = public as $$
  select exists (
    select 1 from group_invites i
    where i.group_id = gid and lower(i.email) = lower(my_email())
  );
$$;

create or replace function can_post(gid uuid)
returns boolean
language sql security definer set search_path = public as $$
  select is_group_owner(gid) or exists (
    select 1 from group_members m
    join groups g on g.id = m.group_id
    where m.group_id = gid and m.user_id = auth.uid() and m.role <> 'pending'
      and ((g.who_can_post = 'member' and m.role in ('member', 'organizer', 'owner'))
           or (g.who_can_post = 'organizer' and m.role in ('owner', 'organizer'))
           or (g.who_can_post = 'owner' and m.role = 'owner'))
  );
$$;

create or replace function can_add(gid uuid)
returns boolean
language sql security definer set search_path = public as $$
  select is_group_owner(gid) or exists (
    select 1 from group_members m
    join groups g on g.id = m.group_id
    where m.group_id = gid and m.user_id = auth.uid() and m.role <> 'pending'
      and ((g.who_can_add = 'member' and m.role in ('member', 'organizer', 'owner'))
           or (g.who_can_add = 'organizer' and m.role in ('owner', 'organizer'))
           or (g.who_can_add = 'owner' and m.role = 'owner'))
  );
$$;

-- 2) Make sure RLS is enabled -------------------------------------------------

alter table groups enable row level security;
alter table group_members enable row level security;
alter table group_invites enable row level security;
alter table group_messages enable row level security;
alter table group_events enable row level security;
alter table group_reminders enable row level security;
alter table profiles enable row level security;

-- 2b) profiles ----------------------------------------------------------------

drop policy if exists profiles_self_select on profiles;
drop policy if exists profiles_self_insert on profiles;
drop policy if exists profiles_self_update on profiles;

create policy profiles_self_select on profiles for select using (auth.uid() = user_id);
create policy profiles_self_insert on profiles for insert with check (auth.uid() = user_id);
create policy profiles_self_update on profiles for update using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- 3) groups -------------------------------------------------------------------

drop policy if exists groups_member_select on groups;
drop policy if exists groups_owner_insert on groups;
drop policy if exists groups_owner_update on groups;
drop policy if exists groups_owner_delete on groups;

create policy groups_member_select on groups
  for select using (is_group_member(id) or owner_id = auth.uid() or is_pending_member(id));

create policy groups_owner_insert on groups
  for insert with check (owner_id = auth.uid());

create policy groups_owner_update on groups
  for update using (owner_id = auth.uid()) with check (owner_id = auth.uid());

create policy groups_owner_delete on groups
  for delete using (owner_id = auth.uid());

-- 4) group_members ------------------------------------------------------------

drop policy if exists gm_member_select on group_members;
drop policy if exists gm_self_insert on group_members;
drop policy if exists gm_self_update on group_members;
drop policy if exists gm_owner_update on group_members;
drop policy if exists gm_self_or_owner_delete on group_members;

create policy gm_member_select on group_members
  for select using (is_group_member(group_id) or is_group_owner(group_id) or user_id = auth.uid());

create policy gm_self_insert on group_members
  for insert with check (
    user_id = auth.uid() and (is_group_owner(group_id) or (has_invite(group_id) and role = 'member'))
  );

create policy gm_self_update on group_members
  for update using (user_id = auth.uid()) with check (user_id = auth.uid());

create policy gm_owner_update on group_members
  for update using (is_group_owner(group_id)) with check (is_group_owner(group_id));

create policy gm_self_or_owner_delete on group_members
  for delete using (user_id = auth.uid() or is_group_owner(group_id));

create or replace function guard_member_role()
returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    if new.role not in ('member', 'pending')
       and not is_group_owner(new.group_id)
       and not exists (
         select 1 from group_members m
         where m.group_id = new.group_id and m.user_id = new.user_id and m.role = new.role
       ) then
      raise exception 'Only the group owner can assign a non-member role';
    end if;
    return new;
  end if;
  if new.group_id is distinct from old.group_id or new.user_id is distinct from old.user_id then
    raise exception 'group_id and user_id are immutable';
  end if;
  if new.role is distinct from old.role and not is_group_owner(new.group_id) then
    raise exception 'Only the group owner can change a member role';
  end if;
  return new;
end $$;

drop trigger if exists guard_member_role_trg on group_members;
create trigger guard_member_role_trg
  before insert or update on group_members
  for each row execute function guard_member_role();

-- 5) group_invites ------------------------------------------------------------

drop policy if exists gi_member_or_invitee_select on group_invites;
drop policy if exists gi_owner_insert on group_invites;
drop policy if exists gi_owner_delete on group_invites;

create policy gi_member_or_invitee_select on group_invites
  for select using (is_group_member(group_id) or lower(email) = lower(my_email()));

create policy gi_owner_insert on group_invites
  for insert with check (is_group_owner(group_id));

create policy gi_owner_delete on group_invites
  for delete using (is_group_owner(group_id) or lower(email) = lower(my_email()));

-- 6) group_messages -----------------------------------------------------------

alter table group_messages add column if not exists is_deleted boolean not null default false;

drop policy if exists msg_member_select on group_messages;
drop policy if exists msg_member_insert on group_messages;
drop policy if exists msg_sender_or_owner_update on group_messages;
drop policy if exists msg_sender_or_owner_delete on group_messages;

create policy msg_member_select on group_messages
  for select using (is_group_member(group_id) or is_group_owner(group_id));

create policy msg_member_insert on group_messages
  for insert with check (can_post(group_id) and sender_id = auth.uid());

create policy msg_sender_or_owner_update on group_messages
  for update using (sender_id = auth.uid() or is_group_owner(group_id))
  with check (sender_id = auth.uid() or is_group_owner(group_id));

create policy msg_sender_or_owner_delete on group_messages
  for delete using (sender_id = auth.uid() or is_group_owner(group_id));

-- 7) group_events -------------------------------------------------------------

drop policy if exists ev_member_select on group_events;
drop policy if exists ev_member_insert on group_events;
drop policy if exists ev_member_delete on group_events;

create policy ev_member_select on group_events
  for select using (is_group_member(group_id) or is_group_owner(group_id));

create policy ev_member_insert on group_events
  for insert with check (can_add(group_id));

create policy ev_member_delete on group_events
  for delete using (can_add(group_id) or is_group_owner(group_id));

-- 8) group_reminders ----------------------------------------------------------

drop policy if exists gr_member_select on group_reminders;
drop policy if exists gr_member_insert on group_reminders;
drop policy if exists gr_creator_or_owner_delete on group_reminders;

create policy gr_member_select on group_reminders
  for select using (is_group_member(group_id) or is_group_owner(group_id));

create policy gr_member_insert on group_reminders
  for insert with check (can_add(group_id) and creator_id = auth.uid());

create policy gr_creator_or_owner_delete on group_reminders
  for delete using (creator_id = auth.uid() or is_group_owner(group_id));

-- 9) Join-by-code RPC (robust fallback to email invites) ----------------------

drop function if exists join_group(text);
create function join_group(code text)
returns json
language plpgsql security definer set search_path = public as $$
declare gid uuid; needs_approval boolean; joiner_name text; joiner_email text; joined_role text;
begin
  select id, requires_approval into gid, needs_approval from groups where join_code = code limit 1;
  if gid is null then return json_build_object('group_id', null, 'role', null); end if;
  if needs_approval and has_invite(gid) then needs_approval := false; end if;
  joiner_email := coalesce(my_email(), '');
  select coalesce(nullif(display_name, ''), split_part(joiner_email, '@', 1))
    into joiner_name from profiles where user_id = auth.uid();
  if joiner_name is null then joiner_name := split_part(joiner_email, '@', 1); end if;
  insert into group_members (group_id, user_id, role, display_name, email)
  values (gid, auth.uid(),
          case when needs_approval then 'pending' else 'member' end,
          joiner_name, joiner_email)
  on conflict (group_id, user_id) do update
    set display_name = excluded.display_name, email = excluded.email;
  select role into joined_role from group_members where group_id = gid and user_id = auth.uid();
  return json_build_object('group_id', gid, 'role', joined_role);
end $$;

create or replace function transfer_ownership(gid uuid, new_owner uuid)
returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_group_owner(gid) then
    raise exception 'Only the group owner can transfer ownership';
  end if;
  if not exists (
    select 1 from group_members m
    where m.group_id = gid and m.user_id = new_owner and m.role <> 'pending'
  ) then
    raise exception 'The new owner must be a member of the group';
  end if;
  update group_members set role = 'owner' where group_id = gid and user_id = new_owner;
  update group_members set role = 'organizer' where group_id = gid and user_id = auth.uid();
  update groups set owner_id = new_owner where id = gid;
end $$;

create or replace function approve_member(gid uuid, member uuid)
returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_group_owner(gid) then
    raise exception 'Only the group owner can approve members';
  end if;
  update group_members set role = 'member'
  where group_id = gid and user_id = member and role = 'pending';
end $$;

create or replace function delete_my_account()
returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then
    raise exception 'Not signed in';
  end if;
  delete from group_invites where lower(email) = lower(my_email());
  delete from auth.users where id = auth.uid();
end $$;

create or replace function my_invites()
returns table (group_id uuid, name text, color_hex text, symbol_name text, join_code text, kind text)
language sql security definer set search_path = public as $$
  select g.id, g.name, g.color_hex, g.symbol_name, g.join_code, g.kind
  from group_invites i
  join groups g on g.id = i.group_id
  where lower(i.email) = lower(my_email());
$$;

-- 9b) Per-member grades (owner/organizer assign; a member sees only their own) --

create or replace function is_group_leader(gid uuid)
returns boolean
language sql security definer set search_path = public as $$
  select exists (
    select 1 from group_members m
    where m.group_id = gid and m.user_id = auth.uid() and m.role in ('owner', 'organizer')
  );
$$;

create table if not exists member_grades (
  group_id uuid not null references groups (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  grade text not null default '',
  updated_at timestamptz not null default now(),
  primary key (group_id, user_id)
);

alter table member_grades enable row level security;

drop policy if exists mg_select on member_grades;
drop policy if exists mg_leader_write on member_grades;

create policy mg_select on member_grades
  for select using (user_id = auth.uid() or is_group_leader(group_id));

create policy mg_leader_write on member_grades
  for all using (is_group_leader(group_id)) with check (is_group_leader(group_id));

create or replace function set_member_grade(gid uuid, member uuid, grade text)
returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_group_leader(gid) then
    raise exception 'Only the group owner or an organizer can set grades';
  end if;
  if not exists (
    select 1 from group_members m
    where m.group_id = gid and m.user_id = member and m.role <> 'pending'
  ) then
    raise exception 'That user is not a member of this group';
  end if;
  insert into member_grades (group_id, user_id, grade, updated_at)
  values (gid, member, grade, now())
  on conflict (group_id, user_id) do update set grade = excluded.grade, updated_at = now();
end $$;

create or replace function set_all_member_grades(gid uuid, grade text)
returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_group_leader(gid) then
    raise exception 'Only the group owner or an organizer can set grades';
  end if;
  insert into member_grades (group_id, user_id, grade, updated_at)
  select gid, m.user_id, grade, now()
  from group_members m
  where m.group_id = gid and m.role = 'member' and m.user_id is not null
  on conflict (group_id, user_id) do update set grade = excluded.grade, updated_at = now();
end $$;

create or replace function clean_member_grade()
returns trigger
language plpgsql security definer set search_path = public as $$
begin
  delete from member_grades where group_id = old.group_id and user_id = old.user_id;
  return old;
end $$;

drop trigger if exists trg_clean_member_grade on group_members;
create trigger trg_clean_member_grade after delete on group_members
  for each row execute function clean_member_grade();

-- 10) Refresh the API cache ---------------------------------------------------

notify pgrst, 'reload schema';
