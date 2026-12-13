# Ghiza-o-Sehat — Dataset Audit & Model V3 Improvement Plan

> **Non-Destructive Guarantee**: Zero existing project files, V1/V2 models, or original dataset folders were modified. Everything for V3 lives inside `model_v3_improvement/` and `C:\Users\DELL\Downloads\ghiza_v3_split`.

---

## 1. What Images Were Used So Far (Model V2 Audit)

Your current **Model V2** (`EfficientNet-B0`, 36 classes, `72.57%` Top-1 / `90.18%` Top-3) was built from two folders:
1. **`SmartFoodAnalyzer-Dataset` (SMF)**: 32 classes (originally 14,732 raw files across 63 folders).
2. **`ghiza_dataset_v2` (GV2)**: 17 folders (817 files).

### Key Finding on `izbaiman/food-images`
A byte-level MD5 audit across your local `C:\Users\DELL\Downloads\Food Images\dataset` (`izbaiman/food-images`, 210 folders, 7,260 images) proved:
- **816 / 816 images in `ghiza_dataset_v2` came directly from `izbaiman/food-images`** — meaning most matching classes from `izbaiman/food-images` were *already* used in V2.
- However, **several useful folders in `izbaiman/food-images` were missed in V2**:
  - `kadhi_pakoda` (+35 unique photos added to `kadhi_pakora`)
  - `chicken_Tandory` + unused `chicken_tikka` (+49 unique photos added to `chicken_tikka`)
  - `Beef Kufta` + unused `kofta` (+25 unique photos added to `kofta`)
  - Plus extra clean images from `aloo_gobi`, `bhindi_masala`, `naan`, `chapati`, `jalebi`, `biryani`, `dal_tadka`, `chana_masala`.

### Why Model V2 Plateaued at 72.57%
Look at **`UniqueOrig`** (real distinct original photos, excluding pre-baked `_aug` copies):
- **19 out of 36 classes still have fewer than 100 unique original photos!**
- The 5 most severely data-starved dishes have **only 41–68 real photos total**:
  - `dal_tadka`: **41** (`29 train / 6 val / 6 test`)
  - `chicken_roast`: **41** unique originals (padded with `_aug` copies)
  - `jalebi`: **43** (`31 train / 6 val / 6 test`)
  - `chana_masala`: **45** (`31 train / 7 val / 7 test`)
  - `aloo_gosht`: **53** (`37 train / 8 val / 8 test`)
  - `biryani`: **68** (`48 train / 10 val / 10 test`)

Simply training Model V2 for more epochs on the same small set causes overfitting. Adding real diverse photos to those starved classes + training with **ConvNeXt-Tiny @ 288×288** gives the biggest real-world accuracy jump.

---

## 2. New V3 Dataset Files Already Generated

Running `python model_v3_improvement/build_v3_dataset.py` generated a brand-new, leakage-free V3 dataset:

| Artifact | Location | Details |
| :--- | :--- | :--- |
| **V3 Split Folder** | `C:\Users\DELL\Downloads\ghiza_v3_split` | `train=5,338` \| `val=878` \| `test=878` \| **Total = 7,094** (up from 6,862 in V2) |
| **V3 Colab Zip** | `C:\Users\DELL\Downloads\ghiza_v3_split.zip` | Ready to upload to Google Drive (`777.7 MB`, zero-leakage verified) |
| **V3 Visual Audit** | `C:\Users\DELL\Downloads\ghiza_v3_split_audit` | Spot-check 5×5 thumbnail grids per class + `quarantine_report_v3.json` |
| **Class Gap CSV** | `model_v3_improvement/reports/v3_class_summary.csv` | Exact per-class counts and `GapTo250` targets |
| **V3 Manifest JSON** | `model_v3_improvement/reports/dataset_manifest_v3.json` | Full reproducibility & deduplication report |
| **V3 Training Notebook** | `model_v3_improvement/GhizaOSehat_Model_V3_Training.ipynb` | ConvNeXt-Tiny / EfficientNetV2-S @ 288×288 + MixUp/CutMix + TTA |

### Quality & Deduplication Applied in V3
- Removed `487` tiny images (`<120px`) & `1` barcode junk file
- Quarantined `117` cross-class duplicates/near-duplicates (MD5 + dHash Hamming ≤ 4)
- Removed `701` within-class exact MD5 duplicates & `476` within-class near-duplicates
- Verified **0% MD5, dHash, and source-group leakage** across `train / val / test`, and **0 `_aug` files** in `val` or `test`.

---

## 3. Priority Classes to Expand Next (Target: 250+ Unique Originals Each)

| Priority | Class | Current Unique Originals | Gap to 250 |
| :--- | :--- | :---: | :---: |
| **Critical (<70)** | `dal_tadka` | 41 | +209 |
| **Critical (<70)** | `chicken_roast` | 41 | +209 |
| **Critical (<70)** | `jalebi` | 43 | +207 |
| **Critical (<70)** | `chana_masala` | 45 | +205 |
| **Critical (<70)** | `chana_chaat` | 50 | +200 |
| **Critical (<70)** | `aloo_gosht` | 53 | +197 |
| **Critical (<70)** | `chapli_kebab` | 53 | +197 |
| **Critical (<70)** | `saag` | 55 | +195 |
| **Critical (<70)** | `malai_boti` | 56 | +194 |
| **Critical (<70)** | `seekh_kebab` | 57 | +193 |
| **Critical (<70)** | `halwa_puri` | 60 | +190 |
| **Critical (<70)** | `samosa` | 60 | +190 |
| **Critical (<70)** | `fish` | 61 | +189 |
| **Critical (<70)** | `haleem` | 63 | +187 |
| **Critical (<70)** | `mixed_sabzi` | 66 | +184 |
| **Critical (<70)** | `biryani` | 68 | +182 |
| **Critical (<70)** | `pakode` | 69 | +181 |
| **Medium (70–130)** | `bhindi`, `aloo_gobi`, `kadhi_pakora`, `kunna`, `chicken_tikka` | 88–129 | +121 to +162 |

---

## 4. Recommended Kaggle Datasets to Boost Those Starved Classes

Download any of these free Kaggle datasets, unzip them into **`model_v3_improvement/extra_datasets/`**, and re-run `python model_v3_improvement/build_v3_dataset.py` — the script will **automatically map aliases** (e.g., `chole` → `chana_masala`, `chicken_biryani` → `biryani`, `pakora` → `pakode`) and **automatically deduplicate** against existing photos!

1. **`bhavikjikadara/indian-food-image-dataset`** (`~1.95 GB`)  
   https://www.kaggle.com/datasets/bhavikjikadara/indian-food-image-dataset  
   *Boosts*: `biryani`, `samosa`, `jalebi`, `dal_tadka`, `chana_masala`, `gulab_jamun`, `chapati`, `naan`
2. **`l33tc0d3r/indian-food-classification`** (`~1.59 GB`)  
   https://www.kaggle.com/datasets/l33tc0d3r/indian-food-classification  
   *Boosts*: `samosa`, `jalebi`, `pakode`, `chapati`, `naan`, `chai_tea`, `chana_masala`, `dal_tadka`
3. **`harishkumardatalab/food-image-classification-dataset`** (`~1.81 GB`)  
   https://www.kaggle.com/datasets/harishkumardatalab/food-image-classification-dataset  
   *Boosts*: `biryani`, `samosa`, `jalebi`, `chicken_tikka`, `chapati`, `naan`, `pakode`
4. **`ahmed10001/pakistani-food-calories-detection-dataset`** (`~161 MB`)  
   https://www.kaggle.com/datasets/ahmed10001/pakistani-food-calories-detection-dataset  
   *Boosts*: Pakistani dishes (`biryani`, `karahi`, `nihari`, `haleem`, `aloo_gosht`, `seekh_kebab`, `samosa`, `paratha`)
5. **`anshulmehtakaggl/themassiveindianfooddataset`** (`~761 MB`)  
   https://www.kaggle.com/datasets/anshulmehtakaggl/themassiveindianfooddataset  
   *Boosts*: `biryani`, `dal_tadka`, `chana_masala`, `jalebi`, `samosa`, `bhindi`, `aloo_gobi`, `kadhi_pakora`, `saag`

*(Optional)* To also teach the PyTorch model itself to reject non-food photos offline (without needing Gemini), create `model_v3_improvement/extra_datasets/not_food/` and put 300+ non-food photos (flowers, selfies, rooms, electronics, documents) inside — `build_v3_dataset.py` will automatically include `not_food` as class #37!

---

## 5. Step-by-Step Workflow to Train & Test Model V3

1. *(Optional, strongly recommended)* Download 1–3 of the Kaggle datasets above and unzip them inside `model_v3_improvement/extra_datasets/`.
2. Rebuild the clean V3 split + zip:
   ```powershell
   python model_v3_improvement/build_v3_dataset.py
   ```
3. Upload `C:\Users\DELL\Downloads\ghiza_v3_split.zip` to Google Drive at `/MyDrive/GhizaOSehat_ML/ghiza_v3_split.zip`.
4. Open `model_v3_improvement/GhizaOSehat_Model_V3_Training.ipynb` in **Google Colab (GPU runtime)** and click **Run All**.
5. Inspect the saved comparison report & confusion matrix in `/MyDrive/GhizaOSehat_ML/models_v3/` — if Model V3 beats Model V2 (`72.57%` Top-1, `90.18%` Top-3, `0.7173` Macro-F1), you can then copy the V3 weights into `backend/model/` and switch `backend/app/core/config.py` when ready.
