CREATE TABLE public.applications (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL UNIQUE,
  full_name text NOT NULL,
  email text NOT NULL,
  phone text NOT NULL,
  age_range text NOT NULL,
  country text NOT NULL,
  address_line1 text NOT NULL,
  address_line2 text NOT NULL DEFAULT '',
  city text NOT NULL,
  region text NOT NULL DEFAULT '',
  postal_code text NOT NULL,
  situation text NOT NULL,
  status text NOT NULL DEFAULT 'submitted',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

GRANT SELECT ON public.applications TO authenticated;
GRANT INSERT (user_id, full_name, email, phone, age_range, country, address_line1, address_line2, city, region, postal_code, situation) ON public.applications TO authenticated;
GRANT UPDATE (full_name, email, phone, age_range, country, address_line1, address_line2, city, region, postal_code, situation, updated_at) ON public.applications TO authenticated;
GRANT ALL ON public.applications TO service_role;
ALTER TABLE public.applications ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Applicants read own application" ON public.applications
  FOR SELECT TO authenticated USING ((select auth.uid()) = user_id);
CREATE POLICY "Applicants create own application" ON public.applications
  FOR INSERT TO authenticated WITH CHECK ((select auth.uid()) = user_id);
CREATE POLICY "Applicants edit own application" ON public.applications
  FOR UPDATE TO authenticated USING ((select auth.uid()) = user_id) WITH CHECK ((select auth.uid()) = user_id);

CREATE TABLE public.payout_details (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL UNIQUE,
  account_holder text NOT NULL,
  bank_name text NOT NULL,
  account_number text NOT NULL,
  routing_code text NOT NULL,
  id_document_path text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

GRANT SELECT, INSERT, UPDATE ON public.payout_details TO authenticated;
GRANT ALL ON public.payout_details TO service_role;
ALTER TABLE public.payout_details ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION public.is_approved_applicant()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.applications
    WHERE user_id = (select auth.uid()) AND status = 'approved'
  );
$$;
REVOKE ALL ON FUNCTION public.is_approved_applicant() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_approved_applicant() TO authenticated, service_role;

CREATE POLICY "Applicants read own payout details" ON public.payout_details
  FOR SELECT TO authenticated USING ((select auth.uid()) = user_id);
CREATE POLICY "Approved applicants add own payout details" ON public.payout_details
  FOR INSERT TO authenticated WITH CHECK ((select auth.uid()) = user_id AND (select public.is_approved_applicant()));
CREATE POLICY "Approved applicants edit own payout details" ON public.payout_details
  FOR UPDATE TO authenticated USING ((select auth.uid()) = user_id AND (select public.is_approved_applicant()))
  WITH CHECK ((select auth.uid()) = user_id AND (select public.is_approved_applicant()));

CREATE POLICY "Approved applicants add own ID document" ON storage.objects
  FOR INSERT TO authenticated WITH CHECK (
    bucket_id = 'id-documents'
    AND (storage.foldername(name))[1] = (select auth.uid())::text
    AND (select public.is_approved_applicant())
  );
CREATE POLICY "Applicants read own ID document" ON storage.objects
  FOR SELECT TO authenticated USING (
    bucket_id = 'id-documents'
    AND (storage.foldername(name))[1] = (select auth.uid())::text
  );
CREATE POLICY "Approved applicants replace own ID document" ON storage.objects
  FOR UPDATE TO authenticated USING (
    bucket_id = 'id-documents'
    AND (storage.foldername(name))[1] = (select auth.uid())::text
    AND (select public.is_approved_applicant())
  );