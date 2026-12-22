import { createClient } from 'npm:@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};
const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status, headers: { ...corsHeaders, 'Content-Type': 'application/json' },
});

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (req.method !== 'POST') return json({ error: 'Method not allowed' }, 405);

  const url = Deno.env.get('SUPABASE_URL');
  const anon = Deno.env.get('SUPABASE_ANON_KEY');
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!url || !anon || !serviceKey) return json({ error: 'Server configuration is incomplete.' }, 500);

  const authHeader = req.headers.get('Authorization') || '';
  const token = authHeader.replace(/^Bearer\s+/i, '');
  if (!token) return json({ error: 'Authentication required.' }, 401);

  const authClient = createClient(url, anon, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: authData, error: authError } = await authClient.auth.getUser(token);
  const actor = authData?.user;
  if (authError || !actor) return json({ error: 'Invalid session.' }, 401);

  const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const [{ data: staff }, { data: roles }] = await Promise.all([
    admin.from('staff').select('role').eq('user_id', actor.id).maybeSingle(),
    admin.from('profile_roles').select('role').eq('user_id', actor.id),
  ]);
  const roleNames = (roles || []).map((x: { role: string }) => String(x.role).toUpperCase());
  const isAuthor = String(staff?.role || '').toLowerCase() === 'admin' || roleNames.includes('AUTHOR');
  const isModerator = !isAuthor && (String(staff?.role || '').toLowerCase() === 'moderator' || roleNames.includes('MODERATOR'));
  if (!isAuthor && !isModerator) return json({ error: 'Insufficient permissions.' }, 403);

  let payload: { action?: string; user_id?: string };
  try { payload = await req.json(); } catch { return json({ error: 'Invalid JSON body.' }, 400); }
  const action = String(payload.action || '');

  if (action === 'list') {
    const { data: usersData, error } = await admin.auth.admin.listUsers({ page: 1, perPage: 1000 });
    if (error) return json({ error: error.message }, 500);
    const users = usersData.users || [];
    const ids = users.map((u) => u.id);
    const [{ data: profiles }, { data: staffRows }, { data: roleRows }] = await Promise.all([
      admin.from('profiles').select('id,nick').in('id', ids),
      admin.from('staff').select('user_id,role').in('user_id', ids),
      admin.from('profile_roles').select('user_id,role').in('user_id', ids),
    ]);
    const profileMap = new Map((profiles || []).map((p: { id: string; nick: string }) => [p.id, p.nick]));
    const privileged = new Set<string>();
    (staffRows || []).forEach((r: { user_id: string; role: string }) => { if (['admin','moderator'].includes(String(r.role).toLowerCase())) privileged.add(r.user_id); });
    (roleRows || []).forEach((r: { user_id: string; role: string }) => { if (['AUTHOR','MODERATOR'].includes(String(r.role).toUpperCase())) privileged.add(r.user_id); });
    const result = users.filter((u) => isAuthor || !privileged.has(u.id)).map((u) => ({
      id: u.id,
      display_name: profileMap.get(u.id) || u.user_metadata?.nick || u.user_metadata?.name || 'Пользователь',
      ...(isAuthor ? { email: u.email || '' } : {}),
      created_at: u.created_at,
      last_sign_in_at: u.last_sign_in_at,
      banned_until: u.banned_until || null,
    }));
    return json({ users: result, scope: isAuthor ? 'author' : 'moderator' });
  }

  if (action !== 'ban' && action !== 'unban') return json({ error: 'Unsupported action.' }, 400);
  const userId = String(payload.user_id || '');
  if (!/^[0-9a-f-]{36}$/i.test(userId)) return json({ error: 'Invalid user ID.' }, 400);
  if (userId === actor.id) return json({ error: 'You cannot block your own account.' }, 403);

  const [{ data: targetStaff }, { data: targetRoles }] = await Promise.all([
    admin.from('staff').select('role').eq('user_id', userId).maybeSingle(),
    admin.from('profile_roles').select('role').eq('user_id', userId),
  ]);
  const protectedTarget = ['admin','moderator'].includes(String(targetStaff?.role || '').toLowerCase())
    || (targetRoles || []).some((r: { role: string }) => ['AUTHOR','MODERATOR'].includes(String(r.role).toUpperCase()));
  if (isModerator && protectedTarget) return json({ error: 'Moderator cannot block AUTHOR, MODERATOR or administrator accounts.' }, 403);

  const { data: updated, error } = await admin.auth.admin.updateUserById(userId, {
    ban_duration: action === 'ban' ? '876000h' : 'none',
  });
  if (error) return json({ error: error.message }, 400);
  return json({ success: true, user_id: userId, banned_until: updated.user?.banned_until || null });
});
