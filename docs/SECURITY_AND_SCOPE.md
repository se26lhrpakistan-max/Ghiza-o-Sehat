# Ghiza-o-Sehat — Section 19 Scope Boundary & Section 20 Security/Privacy Compliance

Reference: `GhizaOSehat_Master_Handoff (4).md` Sections 19 and 20.

## Section 19: Postponed Until Core Is Stable (Deferred Items)

The core MVP enforces human-in-the-loop visual classification (Model V1, 17 classes), manual user weight confirmation, deterministic FAO Pakistan nutrition lookup (`chapati`, `259 kcal/100 g`), Supabase meal logging/weekly analytics, and grounded Gemini explanations. All 12 items below remain intentionally deferred from the codebase:

| Deferred Item | Status | Verification |
| --- | --- | --- |
| Segmentation | Deferred | Only full-frame EfficientNet-B0 (`224x224`) classification is implemented in `backend/app/ml/`. |
| YOLO | Deferred | No YOLO dependency or detector code in `backend/` or `frontend/`. |
| SAM | Deferred | No Segment Anything code or model artifact in the repository. |
| Automatic grams from one photo | Deferred | `portion_grams` is always user-supplied and required (`> 0`) on `POST /estimate-calories` and in `MealScreen`. |
| Custom segmentation dataset | Deferred | No segmentation datasets exist in the repo. |
| Automatic portion estimation | Deferred | UI helper (`PortionGuideWidget`) only pre-fills common reference weights selected explicitly by the user. |
| Complex recommendation engine | Deferred | No collaborative/ranking recommender; weekly stats are deterministic and Gemini only explains facts/habits. |
| Push notifications | Deferred | No Firebase Messaging / local notification SDKs in `frontend/pubspec.yaml`. |
| Social features | Deferred | Single-user private logs only (`auth.uid() = user_id` RLS). |
| iOS | Deferred | Only `frontend/android/` platform target is generated. |
| Web frontend | Deferred | Android-only Flutter target (`frontend/README.md`). |
| ONNX / TFLite optimization | Deferred | Server-side PyTorch CPU inference (`torch>=2.4.0`, Model V1 frozen). |

---

## Section 20: Security & Privacy Checklist

| Control | Implementation | Verification |
| --- | --- | --- |
| Never commit `.env` or API keys | `.gitignore` and `backend/.gitignore` ignore `.env` and `*.env`. Only template `backend/.env.example` is tracked. | `git ls-files "*.env"` empty; `backend/tests/test_security_privacy.py`. |
| Keep Gemini key off Flutter client | `GEMINI_API_KEY` is read solely in `backend/app/core/config.py` and used on FastAPI endpoints (`/explain-meal`, `/weekly-explanation`, `/chat`). | Zero matches in `frontend/lib/` secret grep. |
| Never put Supabase `service_role` key in Flutter | `AuthService` uses only the public Supabase URL and publishable key (`sb_publishable_...`). | Verified in `frontend/lib/services/auth_service.dart`; zero `service_role` in `frontend/`. |
| RLS on user data | `supabase/schema.sql` enables RLS on `public.profiles`, `public.foods`, and `public.meal_logs` scoped to `(select auth.uid()) = id / user_id`. | Verified in `supabase/schema.sql` and Supabase `get_advisors`. |
| Validate upload MIME, container format, pixel bounds & size | `backend/app/services/prediction_service.py` validates normalized MIME type, streams upload in 64 KB chunks aborting at `>10 MB` (`413`), verifies PIL `JPEG`/`PNG`/`WEBP` container format (`400`), checks `<= 25M` pixels (`DecompressionBombError` guarded). | `backend/tests/test_security_privacy.py` & live `/predict` checks. |
| CORS hygiene | `backend/app/main.py` sets `allow_credentials=False` alongside wildcard `allow_origins=["*"]` (no cookie auth). | `backend/tests/test_security_privacy.py`. |
| Do not retain meal images unless opted in | `MealScreen` keeps `_savePhotoThumbnail = false` by default (`Key('savePhotoToggle')`) and only uploads `imageBytes` when the user enables "Save meal photo privately". FastAPI inference processes uploads purely in memory without writing files to disk. | `frontend/test/step20_security_privacy_test.dart`. |
| Private user-scoped storage policies | Bucket `meal-images` in `supabase/schema.sql` has `public = false`, 2 MB limit, JPEG/PNG/WebP MIME restriction, and RLS scoping `(storage.foldername(name))[1] = auth.uid()::text`. | `supabase/schema.sql`. |
| Nutrition guidance stays general, not diagnostic | System prompts in `backend/app/services/gemini_service.py` forbid diagnosis/prescription and every AI response + Result Card shows an educational/non-medical disclaimer. | `backend/tests/test_gemini.py`, `frontend/test/step20_security_privacy_test.dart`. |
| Calories are estimates with stated assumptions | `CalorieEstimate` notes and `MealScreen` Result Card display `"Estimate based on your entered weight and stated FAO assumptions; general wellness only, not medical advice."` alongside FAO source metadata. | `backend/app/data/nutrition_seed.json`, `frontend/test/step20_security_privacy_test.dart`. |
| Model confidence is not nutritional certainty | `PredictResponse.needs_confirmation = True` forces manual confirmation; Prediction Card displays `"Visual model confidence is not nutritional certainty."`. | `frontend/test/step20_security_privacy_test.dart`. |

### External Supabase Auth Advisory Note
Supabase Security Advisor (`get_advisors(type="security")`) reports zero table/RLS/storage issues and one project-level Auth setting warning:
- **`auth_leaked_password_protection` (Disabled)**: Enable HaveIBeenPwned leaked-password checking in the Supabase Dashboard under **Authentication → Policies / Password Security** ([Supabase docs](https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection)).
