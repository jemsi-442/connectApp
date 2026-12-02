-- Fingerprint the small CI fixture, including duplicate rows and sequence state.
-- Stable ordering lets the restored database use a different physical layout.
SELECT format(
  'SELECT %L, count(*), md5(coalesce(string_agg(digest, '''' ORDER BY digest), ''''))
   FROM (SELECT md5(to_jsonb(t)::text) AS digest FROM %I.%I t) rows',
  tablename, schemaname, tablename
) FROM pg_tables WHERE schemaname = 'public' ORDER BY tablename
\gexec

SELECT format('SELECT %L, last_value, is_called FROM %I.%I', sequencename, schemaname, sequencename)
FROM pg_sequences WHERE schemaname = 'public' ORDER BY sequencename
\gexec
