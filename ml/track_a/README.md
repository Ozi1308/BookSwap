# Track A: condition classifier (Like New / Good / Fair)

Status (P2): the training and evaluation pipeline and the in-app inference code are
done and tested end to end on synthetic images. The real model needs the photo
dataset described in `docs/data_plan.md` (minimum 60 books x 3 photos).

## 1. Collect photos
```
ml/track_a/data/labels.csv            book_id,label
ml/track_a/data/photos/<book_id>/1.jpg   front cover
ml/track_a/data/photos/<book_id>/2.jpg   back cover
ml/track_a/data/photos/<book_id>/3.jpg   one inside page
```
`label` is exactly `Like New`, `Good` or `Fair`. Two members label each book
separately; write the agreement rate in the model card. Plain background, cover
names written inside the book, remove EXIF (`exiftool -all= photos/*/*.jpg`).
**Never commit the photos** (`ml/track_a/data/` is in `.gitignore`).

## 2. Train and evaluate (Google Colab)
1. Upload `ml/track_a/` (with `data/`) to Google Drive and open a Colab notebook.
2. `!pip install -q scikit-learn pandas pillow` (TensorFlow is already in Colab).
3. `!python ml/track_a/train_condition_classifier.py --data ml/track_a/data`

It prints the results table and writes:
- `ml/track_a/results/results.md`, `results.json`, `fold_scores.csv` → commit these
- `assets/models/condition_classifier.tflite` and `labels.txt` → commit these

## 3. Run in the app
After the `.tflite` file is in `assets/models/`, run `flutter run`. On the
"List a Textbook" screen, take a photo: the condition field is filled by the model.

Smoke test without data: `python ml/track_a/train_condition_classifier.py --synthetic --no-pretrained --epochs 5`
(writes `smoke_test_condition_classifier.tflite`, which the app ignores).
