# Extra Datasets Drop-In Folder (Model V3)

Place any newly downloaded Kaggle datasets or your own smartphone food photos inside this folder — organized by dish subfolder name (for example: `biryani/`, `dal_tadka/`, `jalebi/`, `chana_masala/`, `samosa/`, `aloo_gosht/`, or even a nested unzipped Kaggle dataset folder).

Then re-run:
```powershell
python model_v3_improvement/build_v3_dataset.py
```

The builder will automatically:
1. Match folder names & common aliases (defined in `../dataset_v3_sources.json`).
2. Filter out tiny (`<120px`) or corrupted files.
3. Deduplicate exact & near-duplicate images against `SMF`, `GV2`, and `izbaiman/food-images` so zero leakage occurs between `train`, `val`, and `test`.
4. Output an updated `C:\Users\DELL\Downloads\ghiza_v3_split.zip` ready for Colab GPU training.

### Optional 37th `not_food` class
If you also add a `not_food/` folder here with 300+ non-food photos (flowers, people, desks, cars, documents), `build_v3_dataset.py` will automatically include it so the PyTorch classifier learns to reject non-food photos even offline.
