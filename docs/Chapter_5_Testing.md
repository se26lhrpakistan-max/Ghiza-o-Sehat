# Chapter 5: Testing [SQA Introduction & Test Cases]

## 5.1. Introduction to Testing

Software testing is an integral phase of the software development life cycle that ensures the correctness, reliability, security, and maintainability of the delivered system. For **Ghiza-o-Sehat**—an AI-assisted Pakistani diet and wellness mobile application combining a Flutter Android frontend, a FastAPI and PyTorch (EfficientNet-B0 V2) inference backend, a curated FAO/USDA nutrition engine, Supabase authentication and Row Level Security (RLS) persistence, and grounded Google Gemini AI guidance—a multi-layered testing strategy was executed.

Verification combined three complementary layers:

1. **Automated Backend Test Suite (`pytest`)**: 78 automated unit, API contract, nutrition, analytics, Gemini integration, and security/privacy tests (`backend/tests/test_api.py`, `test_nutrition.py`, `test_summary.py`, `test_gemini.py`, and `test_security_privacy.py`), all passing (`78/78`).
2. **Automated Frontend Widget & Contract Test Suite (`flutter test`)**: Widget and mock-HTTP integration tests covering authentication flows, meal scanning, confirmation gating, curry disambiguation, meal history CRUD, weekly analytics, trilingual localization (`en`, `ur`, `roman_ur`), Gemini insights, and privacy controls.
3. **Physical Device & ML Evaluation Testing**: End-to-end execution on physical Android hardware (**Samsung Galaxy A06 / SM A065F**, Android 14 / API 34) connected to the live FastAPI server, Supabase cloud backend, and Gemini API, alongside held-out dataset evaluation of **EfficientNet-B0 Model V2** (36 Pakistani food classes; 6,862 total images; **72.57% Top-1 accuracy** and **90.18% Top-3 accuracy** on 835 held-out test images, Macro F1 = `0.7173`, Weighted F1 = `0.7284`, up from Model V1's 17 classes and 67.41% test accuracy).

The testing strategy is divided into four major categories:

- Black Box Testing (Functional Testing)
- White Box Testing (Structural Testing)
- Performance Testing
- System and Regression Testing

---

## 5.2. Black Box Testing

Black Box Testing evaluates the system strictly from an external perspective: inputs are supplied through the mobile interface or REST API endpoints, and outputs are verified against functional specifications without relying on internal code structure. The following black-box techniques were applied to Ghiza-o-Sehat.

### 5.2.1. Equivalence Partitioning (EP)

Equivalence Partitioning divides each input domain into valid and invalid classes so that testing one representative input from each partition adequately validates the behavior of the entire class.

*Table 5.1: Equivalence Partitioning – User Registration (UC_01)*

| Test Case | Input Class | Display Name | Email | Password / Confirm | Expected Output |
| --- | --- | --- | --- | --- | --- |
| EP-01 | Valid | Ayesha Khan | ayesha@example.com | Pass1234 / Pass1234 | Registration succeeds via Supabase Auth; profile row created with chosen language (`en`/`ur`/`roman_ur`); user enters Home screen or sees email-confirmation notice |
| EP-02 | Invalid (empty name) | (blank) | ayesha@example.com | Pass1234 / Pass1234 | Validation error: `"Enter your display name."` |
| EP-03 | Invalid (malformed email) | Ayesha Khan | notanemail | Pass1234 / Pass1234 | Validation error: `"Enter a valid email address."` |
| EP-04 | Invalid (short password) | Ayesha Khan | ayesha@example.com | abc1234 / abc1234 | Validation error: `"Password must be at least 8 characters."` |
| EP-05 | Invalid (password mismatch) | Ayesha Khan | ayesha@example.com | Pass1234 / Pass9999 | Validation error: `"Passwords do not match."` |
| EP-06 | Invalid (duplicate email) | Ayesha Khan | existing@example.com | Pass1234 / Pass1234 | Auth error banner: `"An account with this email already exists. Try signing in instead."` |

*Table 5.2: Equivalence Partitioning – User Login (UC_02)*

| Test Case | Input Class | Email | Password | Expected Output |
| --- | --- | --- | --- | --- |
| EP-07 | Valid | registered@example.com | correctPass8 | Sign-in succeeds; Supabase session active; redirected to `HomeScreen` with user's preferred language applied |
| EP-08 | Invalid (wrong credentials) | registered@example.com | wrongPass8 | Auth error banner: `"Invalid email or password. Please check your credentials."` |
| EP-09 | Invalid (unconfirmed email) | unverified@example.com | correctPass8 | Auth error banner: `"Please confirm your email address from your inbox before signing in."` |
| EP-10 | Invalid (blank fields) | (blank) | (blank) | Field validation errors: `"Enter your email address."` and `"Enter your password."` |

*Table 5.3: Equivalence Partitioning – Calorie Estimation Engine (`POST /estimate-calories`)*

| Test Case | Input Class | `confirmed_food` | `food_confirmed` | `portion_grams` | Expected Output |
| --- | --- | --- | --- | --- | --- |
| EP-11 | Valid (canonical FAO dish) | `"chapati"` | `true` | `50` | HTTP 200; `status: "estimated"`, `kcal_per_100g: 259`, `calories: 129.5`, FAO Pakistan citation |
| EP-12 | Valid (dish alias) | `"roti"` | `true` | `50` | HTTP 200; resolves alias to `"chapati"`, `calories: 129.5` |
| EP-13 | Valid (V2 curated dish) | `"biryani"` | `true` | `200` | HTTP 200; `status: "estimated"`, `kcal_per_100g: 197`, `calories: 394.0` |
| EP-14 | Valid (ambiguous visual class) | `"creamy_chicken_curry"` | `true` | `150` | HTTP 200; `status: "unavailable"`, reason requests specific dish confirmation, no calorie field |
| EP-15 | Valid (unsupported food) | `"unknown_food"` | `true` | `100` | HTTP 200; `status: "unavailable"`, reason: `"No supported nutrition data for this food."`, no calorie field |
| EP-16 | Invalid (unconfirmed / non-boolean) | `"chapati"` | `false` or `"true"` | `50` | HTTP 422 Unprocessable Entity (explicit boolean `true` required) |

*Table 5.4: Equivalence Partitioning – Meal Image Upload (`POST /predict`)*

| Test Case | Input Class | Uploaded File | Expected Output |
| --- | --- | --- | --- |
| EP-17 | Valid (JPEG/PNG/WebP) | Valid 640×480 `image/jpeg` photo | HTTP 200; returns `prediction`, `confidence`, `top3` (3 classes), `model_version: "v2"`, `needs_confirmation: true` |
| EP-18 | Invalid (unsupported MIME) | `notes.txt` (`text/plain`) | HTTP 400; `"Unsupported file type: 'text/plain'..."` |
| EP-19 | Invalid (spoofed / corrupted bytes) | GIF/BMP or random bytes labeled `image/jpeg` | HTTP 400; `"Unsupported image format..."` or `"Invalid or corrupted image file..."` |
| EP-20 | Invalid (empty file) | 0-byte file (`image/jpeg`) | HTTP 400; `"The uploaded file is empty."` |

---

### 5.2.2. Boundary Value Analysis (BVA)

Boundary Value Analysis targets the exact edges of valid and invalid input ranges where off-by-one and constraint defects most frequently appear.

*Table 5.5: BVA – Password & Display Name Validation (`RegisterScreen`)*

| Test Case | Field & Boundary | Input Value | Expected Result |
| --- | --- | --- | --- |
| BVA-01 | Password below minimum | 7 chars (`"abcdefg"`) | Error: `"Password must be at least 8 characters."` |
| BVA-02 | Password at minimum | 8 chars (`"abcdefgh"`) | Accepted; registration proceeds |
| BVA-03 | Password above minimum | 9 chars (`"abcdefghi"`) | Accepted; registration proceeds |
| BVA-04 | Display name empty (below min) | 0 chars (`""` / whitespace) | Error: `"Enter your display name."` |
| BVA-05 | Display name at maximum | 120 chars | Accepted; matches Supabase `check (char_length <= 120)` |
| BVA-06 | Display name above maximum | 121 chars | Error: `"Name must be 120 characters or fewer."` |

*Table 5.6: BVA – Portion Weight Validation (`EstimateCaloriesRequest`)*

| Test Case | Weight Boundary | Input Value (`portion_grams`) | Expected Result |
| --- | --- | --- | --- |
| BVA-07 | Negative value | `-1` | HTTP 422 rejected (client shows `"Enter a positive weight in grams, such as 50."`) |
| BVA-08 | Zero boundary | `0` | HTTP 422 rejected (`gt=0` constraint) |
| BVA-09 | Just above zero | `0.1` | HTTP 200; `chapati` returns `0.259 kcal` |
| BVA-10 | Typical positive decimal | `75.5` | HTTP 200; `chapati` returns `195.545 kcal` |
| BVA-11 | Non-finite numeric value | `NaN` / `Infinity` | HTTP 422 rejected (`allow_inf_nan=False`) |

*Table 5.7: BVA – Image Upload Size & Resolution Bounds (`prediction_service.py`)*

| Test Case | Resource Boundary | Input Value | Expected Result |
| --- | --- | --- | --- |
| BVA-12 | File size at minimum invalid | `0 bytes` | HTTP 400 (`"The uploaded file is empty."`) |
| BVA-13 | File size at maximum valid | `10,485,760 bytes` (10 MB exact, valid JPEG) | Accepted by size guard and passed to PIL verification |
| BVA-14 | File size just above maximum | `10,485,761 bytes` (10 MB + 1 byte) | HTTP 413 (`"File exceeds maximum allowed size of 10 MB."`); stream aborted early |
| BVA-15 | Pixel count at maximum valid | `5000 × 5000` (`25,000,000` pixels) | Accepted by `MAX_IMAGE_PIXELS` guard |
| BVA-16 | Pixel count above maximum | `5001 × 5001` (`25,010,001` pixels) | HTTP 400 (`"Image resolution exceeds maximum allowed limit of 25,000,000 pixels."`) |

*Table 5.8: BVA – Weekly Summary Window Bounds (`WeeklySummaryRequest.days`)*

| Test Case | Window Boundary | Input Value (`days`) | Expected Result |
| --- | --- | --- | --- |
| BVA-17 | Below minimum | `0` | HTTP 422 rejected (`ge=1`) |
| BVA-18 | At minimum | `1` | HTTP 200; returns single-day (`Today`) summary |
| BVA-19 | Standard weekly window | `7` | HTTP 200; returns 7-day rolling breakdown |
| BVA-20 | At maximum | `31` | HTTP 200; returns 31-day breakdown |
| BVA-21 | Above maximum | `32` | HTTP 422 rejected (`le=31`) |

---

### 5.2.3. Decision Table Testing

Decision Table Testing maps combinations of business rules to expected system outcomes. This technique is applied to Ghiza-o-Sehat's deterministic calorie estimation pipeline (`EstimateCaloriesRequest` + `estimate_calories()`), which enforces human-in-the-loop confirmation, strict portion validation, curry disambiguation, and verified FAO/USDA lookup without relying on image pixels or LLMs.

*Table 5.9: Decision Table – `estimate_calories()` & Request Contract*

| Rule | `food_confirmed == true` (StrictBool) | `portion_grams > 0` & Finite | `food == "creamy_chicken_curry"` | Food or Alias in `NUTRITION_DATA` | Expected Output |
| --- | --- | --- | --- | --- | --- |
| R1 | No | – | – | – | HTTP 422 (`"Confirm or correct the food before estimating calories."`) |
| R2 | Yes | No | – | – | HTTP 422 (Validation error: positive finite number required) |
| R3 | Yes | Yes | Yes | – | HTTP 200 (`status: "unavailable"`, requests specific dish confirmation, no calories) |
| R4 | Yes | Yes | No | No | HTTP 200 (`status: "unavailable"`, `"No supported nutrition data for this food."`) |
| R5 | Yes | Yes | No | Yes (direct canonical) | HTTP 200 (`status: "estimated"`, `calories = kcal_per_100g × portion_grams / 100`, citation included) |
| R6 | Yes | Yes | No | Yes (alias match, e.g., `roti` → `chapati`) | HTTP 200 (`status: "estimated"`, resolves to canonical name, deterministic calories & citation) |

*Note: `extra="forbid"` on `EstimateCaloriesRequest` additionally ensures no client payload can inject override fields such as `kcal_per_100g` or `calories`.*

---

### 5.2.4. State Transition Testing

State Transition Testing verifies how the application moves between defined workflow states in response to user and API events. Applied to the 4-step **Meal Scan & Human-in-the-Loop Confirmation State Machine** in `MealScreen` (`frontend/lib/screens/scan_meal_screen.dart`).

*Table 5.10: State Transition – Meal Scan, Confirmation & Logging State Machine*

| Transition ID | Current State | Event | Next State | Output / Guard Behavior |
| --- | --- | --- | --- | --- |
| ST-T1 | Step 0: Idle (No Photo) | Select/capture valid JPEG/PNG/WebP | Step 1: Predicted (Unconfirmed) | Calls `POST /predict`; displays top-3 suggestions; Estimate button disabled (`_confirmed = false`) |
| ST-T2 | Step 1: Predicted (Unconfirmed) | Top prediction is `creamy_chicken_curry` | Step 1b: Disambiguation Required | Displays `CurryDisambiguationCard`; confirmation checkbox disabled (`_canConfirmFood = false`) |
| ST-T3 | Step 1b: Disambiguation Required | User selects `Butter Chicken`, `Chicken Tikka Masala`, or searches another dish | Step 1: Dish Selected (Unconfirmed) | `_food` updated; confirmation checkbox unlocked; prior results cleared |
| ST-T4 | Step 1: Predicted / Selected | User checks `"I confirm this is the food I ate"` | Step 2: Confirmed (Awaiting Portion) | Gram input field, `PortionGuideWidget` chips, and `Estimate calories` button enabled |
| ST-T5 | Step 2: Confirmed | User changes or corrects selected food | Step 1: Dish Selected (Unconfirmed) | `_confirmed` reset to `false`; `_result`, `_explanation`, and `_saved` cleared |
| ST-T6 | Step 2: Confirmed | User enters valid grams (`> 0`) and taps Estimate | Step 3: Result Ready | Calls `POST /estimate-calories`; renders Calorie Result Card (or Unavailable Card), Save button, and AI Insights section |
| ST-T7 | Step 3: Result Ready | User taps `Save meal` (with optional photo toggle) | Step 3b: Saved | Inserts record in Supabase `meal_logs` (uploads thumbnail to private `meal-images` bucket only if opted in); shows snackbar |
| ST-T8 | Any active state (Step 1/2/3) | User selects a new photo or taps Reset | Step 0 / Step 1 (Clean) | All prior `_prediction`, `_confirmed`, `_result`, `_saved`, `_explanation`, and `_weight` fields cleared |
| ST-T9 | Any active state (Step 1/2/3) | User cancels camera/gallery picker (`photo == null`) | Current State (Unchanged) | Existing meal photo, selection, and results remain intact |

---

### 5.2.5. Use Case Testing

Use Case Testing validates complete end-to-end user journeys across the implemented screens, REST endpoints, and Supabase persistence layer.

*Table 5.11: Use Case Testing – UC_01: User Registration & Preferred Language Setup*

| Step | Action | Expected Result | Pass/Fail |
| --- | --- | --- | --- |
| 1 | Launch app while unauthenticated | `LoginScreen` displayed with language switcher chips (`English`, `اردو`, `Roman Urdu`) | Pass |
| 2 | Tap `"Create account"` | `RegisterScreen` opens with Display Name, Email, Preferred Language dropdown, Password, and Confirm Password fields | Pass |
| 3 | Enter valid name, email, language (`ur`), 8+ char matching passwords → tap `Create account` | Supabase Auth creates user; `on_auth_user_created` Postgres trigger populates `public.profiles`; app switches to selected language | Pass |
| 4 | Restart app after confirmation/sign-in | Active Supabase session restored; app opens directly to `HomeScreen` | Pass |

*Table 5.12: Use Case Testing – UC_02: User Login*

| Step | Action | Expected Result | Pass/Fail |
| --- | --- | --- | --- |
| 1 | Open app after sign-out | `LoginScreen` rendered | Pass |
| 2 | Enter registered email and valid password → tap `Sign in` | Supabase Auth validates credentials; `AuthGate` transitions to `HomeScreen` | Pass |
| 3 | Enter registered email with wrong password | Error banner displays `"Invalid email or password. Please check your credentials."` | Pass |
| 4 | Enter malformed email (`user@`) | Inline validator blocks submission with `"Enter a valid email address."` | Pass |

*Table 5.13: Use Case Testing – UC_03: User Sign Out*

| Step | Action | Expected Result | Pass/Fail |
| --- | --- | --- | --- |
| 1 | Tap Sign Out icon on `HomeScreen` AppBar | `AuthService.signOut()` clears Supabase session token | Pass |
| 2 | Observe navigation transition | `AuthGate` stream emits `null` user and switches cleanly to `LoginScreen` | Pass |
| 3 | Relaunch application | App remains on `LoginScreen` until user authenticates again | Pass |

*Table 5.14: Use Case Testing – UC_04: Scan Meal Photo & Visual Food Recognition*

| Step | Action | Expected Result | Pass/Fail |
| --- | --- | --- | --- |
| 1 | Navigate to `Scan` tab | Backend `/classes` loads all 36 Pakistani food classes; step indicator shows `1. Photo` | Pass |
| 2 | Tap `"Select food photograph"` or `"Take photo with camera"` and pick a meal photo | Multipart `POST /predict` sends verified image bytes to FastAPI | Pass |
| 3 | Receive EfficientNet-B0 V2 inference response | Top predicted dish and confidence % shown alongside Top-3 candidate chips | Pass |
| 4 | Inspect confirmation notice | Disclaimer `"Visual model confidence is not nutritional certainty."` displayed; Estimate button remains disabled | Pass |
| 5 | Select a different photo | Previous prediction, confirmation checkbox, weight, and calorie card reset completely | Pass |

*Table 5.15: Use Case Testing – UC_05: Human-in-the-Loop Food Confirmation & Curry Disambiguation*

| Step | Action | Expected Result | Pass/Fail |
| --- | --- | --- | --- |
| 1 | Review top prediction (`biryani`) and tap `"Choose another food"` | `FoodSearchDialog` opens searchable list of all 36 localized food classes | Pass |
| 2 | Select corrected dish (`chapati`) | Selected food updates to `chapati`; confirmation checkbox remains unchecked until user confirms | Pass |
| 3 | Receive/select ambiguous class `creamy_chicken_curry` | `CurryDisambiguationCard` prompts user to pick `Butter Chicken`, `Chicken Tikka Masala`, or `Other / Search`; confirmation checkbox locked | Pass |
| 4 | Choose specific dish and check `"I confirm this is the food I ate"` | Step indicator advances to `3. Portion`; portion weight controls unlock | Pass |

*Table 5.16: Use Case Testing – UC_06: Deterministic Portion Entry & Calorie Estimation*

| Step | Action | Expected Result | Pass/Fail |
| --- | --- | --- | --- |
| 1 | Tap a reference chip in `PortionGuideWidget` or type `50` in cooked weight field | Weight field populates `50` g with reminder that weight comes from the user | Pass |
| 2 | Enter invalid weight (`0` or `-10`) and tap `Estimate calories` | Blocked locally with `"Enter a positive weight in grams, such as 50."`; no invalid request sent | Pass |
| 3 | Enter `50` for confirmed `chapati` and tap `Estimate calories` | `POST /estimate-calories` returns `129.5 kcal` (`259 kcal per 100 g`), FAO Pakistan source reference, and non-medical disclaimer | Pass |
| 4 | Confirm unsupported dish (`butter_chicken`) with `150` g and estimate | Displays `"Nutrition data unavailable"` with backend reason and zero invented calorie values | Pass |

*Table 5.17: Use Case Testing – UC_07: Save Meal Log & Manage Meal History*

| Step | Action | Expected Result | Pass/Fail |
| --- | --- | --- | --- |
| 1 | Verify `"Save meal photo privately"` toggle state on Result Card | Toggle defaults to `OFF` (privacy-by-default) | Pass |
| 2 | Tap `Save meal` | Row inserted into Supabase `public.meal_logs` scoped to `auth.uid()`; confirmation snackbar shown | Pass |
| 3 | Open `History` tab and filter by `Last 7 Days` / `With Calories` | Saved meal appears with date/time, dish label, portion grams, and calories (or unavailable badge) | Pass |
| 4 | Edit a saved meal's portion weight and save | Calls `/estimate-calories` for updated weight and updates `meal_logs` row cleanly | Pass |
| 5 | Tap Delete and confirm in dialog | Record removed from `meal_logs` (and private storage object removed if thumbnail existed); UI refreshes | Pass |

*Table 5.18: Use Case Testing – UC_08: Deterministic Weekly Analytics & AI Narrative*

| Step | Action | Expected Result | Pass/Fail |
| --- | --- | --- | --- |
| 1 | Open `Weekly` tab with logged meals | Displays deterministic KPIs (total meals, verified calories, active-day average, variety count), 7-day bar chart, and most frequent foods | Pass |
| 2 | Tap previous-week arrow (`<`) | Shifts 7-day window back 7 days and recalculates totals deterministically | Pass |
| 3 | Log an unavailable-calorie meal and view summary | Counted in total meals and grams, excluded from verified calorie totals/averages without skewing numbers | Pass |
| 4 | Tap `"Generate AI Weekly Summary"` in chosen language | Calls `POST /weekly-explanation`; displays headline, grounded highlights, next-week habit focus, and disclaimer | Pass |

*Table 5.19: Use Case Testing – UC_09: Multilingual Pakistani Wellness Coach & Meal Insights*

| Step | Action | Expected Result | Pass/Fail |
| --- | --- | --- | --- |
| 1 | Open `Coach` tab | Displays language chips (`English`, `اردو`, `Roman Urdu`), `Recent meals` context toggle, starter prompts, and safety disclaimer | Pass |
| 2 | Send a nutrition question (e.g., `"How should I balance biryani with salad or raita?"`) | Calls `POST /chat` with conversation history and optional recent meals; displays grounded reply and follow-up chips | Pass |
| 3 | Switch language chip to `اردو` or `Roman Urdu` and ask a follow-up | Gemini responds strictly in Urdu script (RTL) or Roman Urdu without inventing calorie figures | Pass |
| 4 | Tap `"Get AI Meal Insights"` on a scanned meal Result Card | Calls `POST /explain-meal`; renders meal summary, 2–3 Pakistani healthier swaps, portion tip, and disclaimer | Pass |

---

## 5.3. White Box Testing

White Box Testing examines the internal control flow, branch conditions, and executable paths of Ghiza-o-Sehat's core Python backend services and Flutter client logic.

### 5.3.1. Cyclomatic Complexity

Cyclomatic Complexity ($CC$) is calculated using McCabe's formula:

$$CC = E - N + 2P$$

where $E$ is the number of control-flow edges, $N$ is the number of nodes, and $P$ is the number of connected components. For structured single-entry/single-exit methods, this simplifies to $CC = D + 1$, where $D$ is the count of decision predicates (`if`, `while`, `for`, `except`, conditional expressions, and short-circuit boolean operators).

*Table 5.20: Cyclomatic Complexity – Key Methods*

| Method | File Location | Decision Points ($D$) | Cyclomatic Complexity ($CC$) |
| --- | --- | --- | --- |
| `get_gemini_client()` | `backend/app/services/gemini_service.py` | 1 | 2 |
| `_should_try_fallback()` | `backend/app/services/gemini_service.py` | 2 | 3 |
| `estimate_calories()` | `backend/app/services/nutrition_service.py` | 3 | 4 |
| `predict_food_image()` | `backend/app/services/prediction_service.py` | 3 | 4 |
| `_estimate()` | `frontend/lib/screens/scan_meal_screen.dart` | 5 | 6 |
| `validate_image_upload()` | `backend/app/services/prediction_service.py` | 6 | 7 |
| `_readableMessage()` | `frontend/lib/services/auth_service.dart` | 6 | 7 |
| `open_and_verify_image()` | `backend/app/services/prediction_service.py` | 8 | 9 |
| `compute_weekly_summary()` | `backend/app/services/summary_service.py` | 12 | 13 |

A cyclomatic complexity of 10 or below is the standard threshold for low-risk, easily maintainable methods. Eight of the nine core methods fall within this threshold. `compute_weekly_summary()` records $CC = 13$ because it aggregates daily totals, food frequencies, active-day vs. full-window averages, and min/max guards in a single deterministic pass; it is fully verified by dedicated unit and API tests in `backend/tests/test_summary.py`.

---

### 5.3.2. Statement Coverage

Statement coverage measures the percentage of executable statements in each module exercised at least once by the test suite.

*Table 5.21: Statement Coverage – Core Backend Service Methods*

| Module / Method | Total Executable Statements | Statements Executed | Coverage % |
| --- | --- | --- | --- |
| `nutrition_service.estimate_calories()` | 9 | 9 | 100.0% |
| `prediction_service.validate_image_upload()` | 19 | 19 | 100.0% |
| `prediction_service.open_and_verify_image()` | 14 | 14 | 100.0% |
| `prediction_service.predict_food_image()` | 15 | 14 | 93.3%* |
| `summary_service.compute_weekly_summary()` | 44 | 44 | 100.0% |
| `gemini_service.get_gemini_client()` | 5 | 5 | 100.0% |
| `gemini_service._should_try_fallback()` | 6 | 6 | 100.0% |
| **Total Core Backend Services** | **112** | **111** | **99.1%** |

*\*The single unexecuted statement in `predict_food_image()` is the defensive `HTTP 503` guard when `food_model.is_ready` is `False`, which cannot trigger during normal FastAPI lifespan operation because model loading completes at startup.*

*Table 5.22: Statement Coverage – `nutrition_service.estimate_calories()`*

| Scenario | Statements Covered |
| --- | --- |
| `food == "creamy_chicken_curry"` | Disambiguation guard and `NutritionUnavailable` return |
| Unsupported dish (`"unknown_food"`) | `ALIAS_TO_CANONICAL` miss, `record is None` guard, `NutritionUnavailable` return |
| Direct canonical dish (`"chapati"`, `50 g`) | Direct lookup, `kcal_per_100g * portion_grams / 100`, `CalorieEstimate` return |
| Aliased dish (`"roti"` → `"chapati"`, `"pakora"` → `"pakode"`) | Lowercase/strip normalization, alias resolution, `CalorieEstimate` return |
| **Total** | **100% statement coverage (9/9 statements)** |

---

### 5.3.3. Decision Coverage (Branch Coverage)

Decision coverage verifies that every `True` and `False` outcome of every conditional branch in a critical function is exercised by test cases. Applied to `validate_image_upload()` in `backend/app/services/prediction_service.py` (verified via `test_api.py` and `test_security_privacy.py`).

*Table 5.23: Branch Coverage – `prediction_service.validate_image_upload()`*

| Decision Predicate | True Branch | False Branch |
| --- | --- | --- |
| `content_type not in settings.ALLOWED_CONTENT_TYPES` | Tested (`text/plain`): raises HTTP `400` | Tested (`image/jpeg; charset=utf-8`): strips params and continues |
| `not chunk` (stream EOF reached) | Tested: exits chunk read loop cleanly | Tested: appends chunk to `buffer` |
| `len(buffer) > max_bytes` (`> 10 MB`) | Tested: aborts read early and raises HTTP `413` | Tested: continues reading bounded stream |
| `len(file_bytes) == 0` | Tested (0-byte file): raises HTTP `400` | Tested (valid image bytes): returns `file_bytes` |
| **Branch Coverage** | **100% (8/8 branches covered)** | |

---

### 5.3.4. Path Coverage

Path coverage verifies every independent execution path through a decision module. Applied to the calorie estimation pipeline (`EstimateCaloriesRequest` + `nutrition_service.estimate_calories()`), which contains 6 independent outcome paths.

*Table 5.24: Path Coverage – Calorie Estimation Pipeline (`estimate_calories()`)*

| Path ID | Execution Conditions | Expected Output |
| --- | --- | --- |
| P1 | `food_confirmed != True` (false, string `"true"`, int `1`, or missing) | HTTP 422 (`ValueError`: confirmation required) |
| P2 | `food_confirmed == True` → `portion_grams <= 0` or `NaN` / `Infinity` / non-numeric | HTTP 422 (strict positive finite weight required) |
| P3 | `food_confirmed == True` → `portion_grams > 0` → `food == "creamy_chicken_curry"` | `NutritionUnavailable` (disambiguation required) |
| P4 | `food_confirmed == True` → `portion_grams > 0` → `food != "creamy_chicken_curry"` → `record is None` | `NutritionUnavailable` (`"No supported nutrition data for this food."`) |
| P5 | `food_confirmed == True` → `portion_grams > 0` → direct canonical match (`chapati`, `biryani`, etc.) | `CalorieEstimate` with exact scaled kcal & citation |
| P6 | `food_confirmed == True` → `portion_grams > 0` → alias match (`roti` → `chapati`, `bhindi_masala` → `bhindi`) | `CalorieEstimate` under canonical food name |

All 6 independent paths are verified automatically by parameterized test vectors in `backend/tests/test_nutrition.py`. **Path coverage: 100% (6/6 paths).**

---

## 5.4. Performance Testing

Performance testing evaluates response latency, inference speed, and UI responsiveness under normal operating conditions. Backend endpoint latencies were benchmarked directly against the FastAPI ASGI application with the loaded PyTorch EfficientNet-B0 V2 (36-class) CPU model, while end-to-end mobile timings were observed on the target physical Android device (**SM A065F**, Android 14).

*Table 5.25: Performance Test Cases*

| Test ID | Scenario | Target | Observed Result | Pass/Fail |
| --- | --- | --- | --- | --- |
| PF-01 | `GET /health` server and model readiness probe | `< 50 ms` | `2.2 ms` | Pass |
| PF-02 | `GET /classes` (36 Pakistani food classes) | `< 50 ms` | `1.9 ms` | Pass |
| PF-03 | `POST /predict` (EfficientNet-B0 V2 CPU inference, 640×480 JPEG) | `< 500 ms` | `60.4 ms` avg (`56.1–63.8 ms`) | Pass |
| PF-04 | `POST /estimate-calories` (deterministic FAO/USDA lookup & scaling) | `< 50 ms` | `2.8 ms` | Pass |
| PF-05 | `POST /weekly-summary` (100 meal logs, 7-day deterministic aggregation) | `< 100 ms` | `4.0 ms` | Pass |
| PF-06 | Full backend automated suite (`pytest`, 78 tests + model startup) | `< 30 s` | `17.04 s` | Pass |
| PF-07 | Gemini AI `/explain-meal` & `/chat` round-trip (`gemini-3.5-flash-lite`, Wi-Fi) | `< 5.0 s` (45 s client timeout) | `~1.5–3.5 s` typical | Pass |
| PF-08 | Supabase `meal_logs` insert & RLS-scoped history query | `< 1.0 s` | `~200–450 ms` | Pass |
| PF-09 | Android app cold start to `AuthGate` / `HomeScreen` (SM A065F) | `< 3.0 s` | `~1.8–2.2 s` | Pass |
| PF-10 | Oversized upload early abort (`> 10 MB` streamed in 64 KB chunks) | `< 200 ms` without full RAM read | `< 50 ms`, aborted at 10 MB limit | Pass |

---

## 5.5. Stress Testing

Stress testing pushes Ghiza-o-Sehat beyond normal operating parameters to verify input-hardening bounds, API failure resilience, and graceful degradation behavior.

*Table 5.26: Stress Test Cases*

| Test ID | Scenario | Condition | Observed Behavior | Assessment |
| --- | --- | --- | --- | --- |
| ST-01 | Oversized image upload | `> 10 MB` payload sent to `/predict` | Streaming reader (`64 KB` chunks) aborts immediately with HTTP `413`; prevents memory exhaustion | Pass |
| ST-02 | Decompression bomb / huge dimensions | Image exceeding `25,000,000` pixels (`5001×5001`) | `open_and_verify_image()` rejects with HTTP `400` before tensor conversion | Pass |
| ST-03 | Spoofed MIME / polyglot file | GIF or BMP bytes uploaded with `image/jpeg` header | PIL container inspection rejects with HTTP `400` (`Unsupported image format`) | Pass |
| ST-04 | Gemini model high demand / rate limit | Upstream Gemini returns HTTP `503` or `429` | `_generate_structured()` automatically retries fallback model candidates; maps exhausted failures to actionable HTTP `502` | Graceful degradation – Pass |
| ST-05 | Malformed / empty Gemini JSON output | Gemini returns invalid JSON or empty string | Caught by `model_validate_json()` and returned as HTTP `502` without crashing FastAPI worker | Graceful degradation – Pass |
| ST-06 | Backend unreachable on default `127.0.0.1:8000` | USB `adb reverse` tunnel dropped or server offline | `ApiService` auto-discovers LAN fallback (`192.168.1.7:8000`) or presents readable error with `Retry` and `Server URL` dialog | Graceful degradation – Pass |
| ST-07 | High-volume mixed meal history | 100+ meal logs across 7–31 days mixing estimated & unavailable dishes | Deterministic summary computes in `4.0 ms`; zero `NaN` or division-by-zero errors when `estimated_days_count == 0` | Pass |
| ST-08 | Missing `GEMINI_API_KEY` | Backend launched without `.env` AI key | AI endpoints return HTTP `503` with setup message; core `/predict`, `/estimate-calories`, and `/weekly-summary` remain 100% available | Graceful degradation – Pass |

---

## 5.6. System Testing

System testing validates that all integrated layers—Flutter Android client, FastAPI/PyTorch inference service, deterministic nutrition engine, Supabase Auth/Postgres/Storage, and Gemini AI—operate cohesively end-to-end on the target Android platform.

*Table 5.27: System Test Cases*

| Test ID | Scenario | Steps | Expected Result | Pass/Fail |
| --- | --- | --- | --- | --- |
| SYS-01 | Full new-user onboarding | Install APK → Register with name, email, password, language → Confirm/Sign in → Land on `HomeScreen` | Profile created via Supabase trigger; backend connection badge turns connected (`36 classes ready`); empty-state prompts shown | Pass |
| SYS-02 | End-to-end scan, confirm, estimate, and log | Select chapati photo → `/predict` returns Top-3 → Confirm dish → Enter `50 g` → `/estimate-calories` → Tap `Save meal` | Displays `129.5 kcal` with FAO citation; persists in Supabase `meal_logs`; immediately reflected in `Today's Summary` and `History` | Pass |
| SYS-03 | End-to-end curry disambiguation | Scan/select `creamy_chicken_curry` → Confirm checkbox locked → Pick `Butter Chicken` → Confirm → Enter `150 g` → Estimate & Save | Disambiguation enforced; saves meal cleanly with `nutrition_status: "unavailable"` and `calories: null` | Pass |
| SYS-04 | Multi-user RLS data & storage isolation | Log meal + private photo as User A → Sign out → Sign in as User B → Inspect History & Storage | Supabase RLS (`auth.uid() = user_id` and `storage.foldername(name)[1]`) isolates User A's records and images from User B | Pass |
| SYS-05 | Privacy-by-default photo handling | Scan and save meal with default toggle (`OFF`); repeat with toggle (`ON`) | Default save writes `image_path = NULL` and stores no file; opted-in save uploads to private `meal-images` bucket with signed URL retrieval | Pass |
| SYS-06 | History edit & delete propagation | Open `History` → Edit portion weight of saved chapati from `50 g` to `100 g` → Check `Weekly` tab → Delete meal | Recalculates to `259.0 kcal`, updates weekly chart/KPIs, and removes row cleanly upon deletion | Pass |
| SYS-07 | Trilingual localization & RTL layout | Switch UI language from `English` → `اردو` → `Roman Urdu` across Home, Scan, Weekly, and Coach | All labels localize accurately; Urdu activates right-to-left (`RTL`) layout; Gemini explanations and chat respond in chosen language | Pass |
| SYS-08 | Security & secret hygiene audit | Inspect Git tracked files, `frontend/lib/` secret references, and CORS middleware headers | `.env` excluded by `.gitignore`; zero `GEMINI_API_KEY` or `service_role` keys in Flutter; CORS uses `allow_credentials=False` | Pass |

---

## 5.7. Regression Testing

Regression testing verifies that incremental Phase 2 additions—Model V2 expansion (17 → 36 classes), full curated nutrition coverage, Supabase persistence/storage, deterministic weekly analytics, Gemini AI integration, and trilingual localization—did not break earlier MVP contracts or safety invariants.

*Table 5.28: Regression Test Suite*

| Test ID | Feature Under Test | Baseline MVP Behavior | Status After Full System Upgrades | Pass/Fail |
| --- | --- | --- | --- | --- |
| REG-01 | ML Inference API (`/health`, `/classes`, `/predict`) | Model V1 (17 classes, `needs_confirmation=true`, Top-3 output) | Upgraded seamlessly to Model V2 (36 classes, 72.57% Top-1 / 90.18% Top-3); response schema preserved | Pass |
| REG-02 | FAO Pakistan chapati calculation | `259 kcal/100 g` (`50 g → 129.5 kcal`, `75.5 g → 195.545 kcal`) | Identical exact output preserved after expanding `nutrition_seed.json` to all 36 V2 dishes | Pass |
| REG-03 | Strict human confirmation gate | `POST /estimate-calories` rejects `food_confirmed != true` and extra fields with `422` | Unaffected by V2 expansion, Supabase logging, and Gemini routes | Pass |
| REG-04 | Creamy curry disambiguation rule | `creamy_chicken_curry` blocked from direct calorie calculation | Still requires specific dish selection in both backend and `CurryDisambiguationCard` | Pass |
| REG-05 | Deterministic weekly summary totals | Pure arithmetic aggregation from confirmed meal logs | Unaffected by adding Gemini `/weekly-explanation`; LLM narrates pre-computed numbers only | Pass |
| REG-06 | Upload security & validation pipeline | MIME normalization, 64 KB chunked 10 MB limit, PIL verify, 25M pixel cap | All 12 security/privacy backend tests pass unchanged | Pass |
| REG-07 | Supabase Auth & RLS policies | `profiles`, `foods`, `meal_logs` scoped to `auth.uid()` | Preserved after adding private `meal-images` bucket and meal update/delete operations | Pass |
| REG-08 | Privacy-by-default photo toggle | `_savePhotoThumbnail` defaults to `false` and resets on new photo | Unaffected by History thumbnail preview feature | Pass |
| REG-09 | Grounded AI disclaimers & safety rules | Non-diagnostic guidance; no invented calorie figures | Verified across `/explain-meal`, `/weekly-explanation`, and `/chat` in all 3 languages | Pass |
| REG-10 | Automated backend regression suite (`pytest`) | Initial 39 MVP tests (inference + nutrition) | Expanded to **78/78 passing tests** with zero regressions | Pass |

---

*Table 5.29: Testing Summary*

| Testing Type | Total Test Cases | Passed | Failed |
| --- | --- | --- | --- |
| Equivalence Partitioning | 20 | 20 | 0 |
| Boundary Value Analysis | 21 | 21 | 0 |
| Decision Table Testing | 6 | 6 | 0 |
| State Transition Testing | 9 | 9 | 0 |
| Use Case Testing | 37 | 37 | 0 |
| White Box Testing (CC, Statement, Branch, Path)* | 27 | 27 | 0 |
| Performance Testing | 10 | 10 | 0 |
| Stress Testing | 8 | 8 | 0 |
| System Testing | 8 | 8 | 0 |
| Regression Testing | 10 | 10 | 0 |
| **Total** | **156** | **156** | **0** |

*\*White Box breakdown: 9 Cyclomatic Complexity audits (Table 5.20), 4 Statement Coverage scenarios (Table 5.22), 8 Branch Coverage outcomes across 4 predicates (Table 5.23), and 6 Path Coverage vectors (Table 5.24).*

All 156 documented test cases passed, backed by 78/78 passing automated backend tests (`pytest`), Flutter widget/contract tests, and physical Android device execution. The system demonstrates functional correctness across all core meal-tracking and AI-coaching workflows, high structural coverage (99.1% statement coverage and 100% branch/path coverage on critical validation and estimation logic), strong performance (`60.4 ms` average CPU inference for 36 Pakistani food classes), graceful degradation under API and network faults, and zero regressions across milestone upgrades.
