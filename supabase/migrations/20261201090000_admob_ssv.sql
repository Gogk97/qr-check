-- ============================================================================
-- AdMob Server-Side Verification (SSV)
-- ----------------------------------------------------------------------------
-- 1. `claim_ad_reward_for(p_user, p_ref)` — klaim reward atas nama pengguna
--    oleh service_role (dipanggil Edge Function `admob-ssv`, bukan dari app).
-- 2. Idempotensi memakai `ad_reward_events.transaction_id` dengan prefiks
--    `ssv:` sehingga callback yang diulang Google tidak menambah kuota dua kali.
--
-- RPC ini TIDAK bisa dipanggil `anon`/`authenticated` — hanya service_role.
-- ============================================================================

CREATE OR REPLACE FUNCTION public.claim_ad_reward_for(
  p_user   uuid,
  p_ref_id text DEFAULT NULL
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_quota INT;
  v_today INT;
  v_ref   TEXT;
BEGIN
  IF p_user IS NULL THEN
    RETURN json_build_object('success', false, 'code', 'UNAUTHORIZED');
  END IF;

  IF NOT public.check_rate_limit_for(p_user, 'claim_ad_reward_ssv', 20, interval '1 hour') THEN
    RETURN json_build_object('success', false, 'code', 'RATE_LIMITED');
  END IF;

  SELECT count(*) INTO v_today
  FROM public.ad_reward_events
  WHERE user_id = p_user AND created_at > now() - interval '1 day';

  IF v_today >= 5 THEN
    RETURN json_build_object('success', false, 'code', 'DAILY_LIMIT_REACHED');
  END IF;

  v_ref := COALESCE(NULLIF(trim(p_ref_id), ''), 'auto_' || gen_random_uuid()::text);

  INSERT INTO public.ad_reward_events (transaction_id, user_id)
  VALUES ('ssv:' || v_ref, p_user)
  ON CONFLICT (transaction_id) DO NOTHING;

  IF NOT FOUND THEN
    SELECT remaining_quota INTO v_quota FROM public.profiles WHERE id = p_user;
    RETURN json_build_object('success', true, 'replayed', true, 'remaining_quota', v_quota);
  END IF;

  UPDATE public.profiles
  SET remaining_quota = remaining_quota + 1, updated_at = now()
  WHERE id = p_user
  RETURNING remaining_quota INTO v_quota;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'code', 'PROFILE_NOT_FOUND');
  END IF;

  INSERT INTO public.quota_ledger (user_id, delta, reason, balance_after, ref_id)
  VALUES (p_user, 1, 'AD_REWARD', v_quota, 'ssv_' || v_ref);

  RETURN json_build_object('success', true, 'remaining_quota', v_quota);
END;
$$;

REVOKE ALL ON FUNCTION public.claim_ad_reward_for(uuid, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.claim_ad_reward_for(uuid, text) TO service_role;
