-- RLS ownership predicates read created_by; expose that column only on rows RLS already restricts to the signed-in owner.
grant select (created_by) on public.business_integration_requests to authenticated;
