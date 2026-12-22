"""BookSwap Track A: book condition classifier (Like New / Good / Fair).

Run in Google Colab (or locally) from the repository root:

    pip install tensorflow scikit-learn pandas pillow
    python ml/track_a/train_condition_classifier.py --data ml/track_a/data

Data layout (photos are NEVER committed to git, see .gitignore):

    ml/track_a/data/labels.csv          book_id,label   (one row per book)
    ml/track_a/data/photos/<book_id>/*.jpg              (3 photos per book)

label is one of: Like New, Good, Fair (same as the app's Condition field).

What the script does (project brief, Track A deep):
  * Model: MobileNetV2 (ImageNet weights, frozen) + a small trained head
    (dropout + softmax). The head is the part we train.
  * Baseline: always predict the most frequent class (DummyClassifier).
  * Evaluation: grouped 5-fold cross-validation by book_id (all photos of a
    book are in the same fold), repeated with 5 random seeds.
  * Metrics: macro-F1 and accuracy, mean +- 95% confidence interval
    (t-interval over the 25 fold scores) and a 1000x bootstrap interval.
  * Export: the final model (trained on all data) as a TFLite file into
    assets/models/, plus labels.txt, results.json and results.md.

--synthetic creates random images so the pipeline can be smoke-tested
without data (the numbers are then meaningless).
"""
import argparse
import json
import random
from pathlib import Path

import numpy as np
import pandas as pd
from PIL import Image
from scipy import stats
from sklearn.dummy import DummyClassifier
from sklearn.metrics import accuracy_score, confusion_matrix, f1_score
from sklearn.model_selection import StratifiedGroupKFold

LABELS = ["Like New", "Good", "Fair"]
IMG_SIZE = 224
SEEDS = [0, 1, 2, 3, 4]
N_FOLDS = 5
ROOT = Path(__file__).resolve().parents[2]


def set_seed(seed):
    import tensorflow as tf

    random.seed(seed)
    np.random.seed(seed)
    tf.random.set_seed(seed)


def load_data(data_dir):
    labels = pd.read_csv(data_dir / "labels.csv")
    bad = set(labels["label"]) - set(LABELS)
    if bad:
        raise ValueError(f"Unknown labels in labels.csv: {bad}")
    images, y, groups = [], [], []
    for row in labels.itertuples():
        folder = data_dir / "photos" / str(row.book_id)
        files = sorted(p for p in folder.glob("*") if p.suffix.lower() in {".jpg", ".jpeg", ".png"})
        if not files:
            print(f"warning: no photos for book {row.book_id}")
        for f in files:
            img = Image.open(f).convert("RGB").resize((IMG_SIZE, IMG_SIZE))
            images.append(np.asarray(img, dtype=np.uint8))
            y.append(LABELS.index(row.label))
            groups.append(str(row.book_id))
    return np.stack(images), np.array(y), np.array(groups)


def synthetic_data(n_books=60, photos_per_book=3, seed=0):
    rng = np.random.default_rng(seed)
    images, y, groups = [], [], []
    for b in range(n_books):
        label = b % 3
        for _ in range(photos_per_book):
            img = rng.integers(0, 255, (IMG_SIZE, IMG_SIZE, 3), dtype=np.uint8)
            images.append(img)
            y.append(label)
            groups.append(f"book{b:03d}")
    return np.stack(images), np.array(y), np.array(groups)


def build_backbone(weights):
    """MobileNetV2 feature extractor. Input: raw RGB 0..255 (the app sends
    raw pixels); the Rescaling layer maps them to [-1, 1]."""
    import tensorflow as tf

    inputs = tf.keras.Input((IMG_SIZE, IMG_SIZE, 3))
    x = tf.keras.layers.Rescaling(1 / 127.5, offset=-1)(inputs)
    base = tf.keras.applications.MobileNetV2(
        input_shape=(IMG_SIZE, IMG_SIZE, 3), include_top=False, pooling="avg", weights=weights
    )
    base.trainable = False
    outputs = base(x, training=False)
    return tf.keras.Model(inputs, outputs, name="backbone")


def build_head(dim, seed):
    import tensorflow as tf

    init = tf.keras.initializers.GlorotUniform(seed=seed)
    head = tf.keras.Sequential(
        [
            tf.keras.Input((dim,)),
            tf.keras.layers.Dropout(0.3, seed=seed),
            tf.keras.layers.Dense(
                len(LABELS),
                activation="softmax",
                kernel_initializer=init,
                kernel_regularizer=tf.keras.regularizers.l2(1e-3),
            ),
        ],
        name="head",
    )
    head.compile(
        optimizer=tf.keras.optimizers.Adam(1e-3),
        loss="sparse_categorical_crossentropy",
        metrics=["accuracy"],
    )
    return head


def train_head(features, y, seed, epochs):
    set_seed(seed)
    head = build_head(features.shape[1], seed)
    # Class weights so an unbalanced class is not ignored.
    counts = np.bincount(y, minlength=len(LABELS))
    weights = {i: len(y) / (len(LABELS) * c) for i, c in enumerate(counts) if c > 0}
    head.fit(features, y, epochs=epochs, batch_size=16, verbose=0, class_weight=weights, shuffle=True)
    return head


def t_interval(values):
    values = np.asarray(values, dtype=float)
    mean = values.mean()
    if len(values) < 2:
        return mean, mean, mean
    half = stats.t.ppf(0.975, len(values) - 1) * values.std(ddof=1) / np.sqrt(len(values))
    return mean, mean - half, mean + half


def bootstrap_interval(y_true, y_pred, groups, metric, n=1000, seed=0):
    """1000x bootstrap over BOOKS (not photos) of the out-of-fold predictions."""
    rng = np.random.default_rng(seed)
    books = np.unique(groups)
    idx_by_book = {b: np.where(groups == b)[0] for b in books}
    scores = []
    for _ in range(n):
        sample = rng.choice(books, size=len(books), replace=True)
        idx = np.concatenate([idx_by_book[b] for b in sample])
        scores.append(metric(y_true[idx], y_pred[idx]))
    return float(np.percentile(scores, 2.5)), float(np.percentile(scores, 97.5))


def macro_f1(a, b):
    return f1_score(a, b, average="macro", labels=list(range(len(LABELS))), zero_division=0)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--data", type=Path, default=ROOT / "ml" / "track_a" / "data")
    ap.add_argument("--synthetic", action="store_true", help="smoke test with random images")
    ap.add_argument("--no-pretrained", action="store_true", help="random backbone (offline smoke test)")
    ap.add_argument("--epochs", type=int, default=60)
    ap.add_argument("--out", type=Path, default=ROOT / "ml" / "track_a" / "results")
    ap.add_argument("--export", type=Path, default=ROOT / "assets" / "models")
    args = ap.parse_args()

    import tensorflow as tf

    if args.synthetic:
        X, y, groups = synthetic_data()
    else:
        X, y, groups = load_data(args.data)
    n_books = len(np.unique(groups))
    print(f"{len(X)} photos, {n_books} books, class counts (books): "
          f"{dict(zip(LABELS, np.bincount(y, minlength=3).tolist()))}")

    weights = None if args.no_pretrained else "imagenet"
    backbone = build_backbone(weights)
    # The backbone is frozen, so features are computed once and reused.
    features = backbone.predict(X, batch_size=32, verbose=0)

    rows = []
    oof = {}  # seed -> out-of-fold predictions
    for seed in SEEDS:
        cv = StratifiedGroupKFold(n_splits=N_FOLDS, shuffle=True, random_state=seed)
        pred_model = np.zeros_like(y)
        pred_base = np.zeros_like(y)
        for fold, (tr, te) in enumerate(cv.split(features, y, groups)):
            assert not set(groups[tr]) & set(groups[te]), "a book is in train and test"
            dummy = DummyClassifier(strategy="most_frequent").fit(features[tr], y[tr])
            pred_base[te] = dummy.predict(features[te])
            head = train_head(features[tr], y[tr], seed * 100 + fold, args.epochs)
            pred_model[te] = head.predict(features[te], verbose=0).argmax(1)
            for name, pred in [("baseline", pred_base), ("model", pred_model)]:
                rows.append({
                    "seed": seed, "fold": fold, "model": name,
                    "macro_f1": macro_f1(y[te], pred[te]),
                    "accuracy": accuracy_score(y[te], pred[te]),
                })
        oof[seed] = (pred_base.copy(), pred_model.copy())
        print(f"seed {seed} done")

    df = pd.DataFrame(rows)
    args.out.mkdir(parents=True, exist_ok=True)
    df.to_csv(args.out / "fold_scores.csv", index=False)

    summary = {"photos": int(len(X)), "books": int(n_books), "folds": N_FOLDS, "seeds": SEEDS,
               "synthetic": bool(args.synthetic), "metrics": {}}
    for name in ["baseline", "model"]:
        part = df[df.model == name]
        summary["metrics"][name] = {}
        for metric in ["macro_f1", "accuracy"]:
            mean, lo, hi = t_interval(part[metric])
            summary["metrics"][name][metric] = {"mean": mean, "ci95_t": [lo, hi]}
        # Bootstrap on the out-of-fold predictions of seed 0.
        idx = 0 if name == "baseline" else 1
        pred = oof[SEEDS[0]][idx]
        summary["metrics"][name]["macro_f1"]["ci95_bootstrap_books"] = list(
            bootstrap_interval(y, pred, groups, macro_f1))
    cm = confusion_matrix(y, oof[SEEDS[0]][1], labels=list(range(len(LABELS))))
    summary["confusion_matrix_seed0"] = {"labels": LABELS, "matrix": cm.tolist()}
    (args.out / "results.json").write_text(json.dumps(summary, indent=2))

    def fmt(m):
        lo, hi = m["ci95_t"]
        return f"{m['mean']:.3f} [{lo:.3f}, {hi:.3f}]"

    md = [
        "| Model | Macro-F1 (mean, 95% CI) | Accuracy (mean, 95% CI) |",
        "|---|---|---|",
    ]
    for name in ["baseline", "model"]:
        m = summary["metrics"][name]
        md.append(f"| {name} | {fmt(m['macro_f1'])} | {fmt(m['accuracy'])} |")
    md.append("")
    md.append(f"{len(X)} photos of {n_books} books; grouped {N_FOLDS}-fold CV by book; "
              f"{len(SEEDS)} seeds; CI = t-interval over {N_FOLDS * len(SEEDS)} fold scores.")
    (args.out / "results.md").write_text("\n".join(md) + "\n")
    print("\n".join(md))

    # Final model: head trained on ALL data, joined with the backbone, to TFLite.
    head = train_head(features, y, SEEDS[0], args.epochs)
    inputs = tf.keras.Input((IMG_SIZE, IMG_SIZE, 3))
    full = tf.keras.Model(inputs, head(backbone(inputs)), name="condition_classifier")
    converter = tf.lite.TFLiteConverter.from_keras_model(full)
    converter.optimizations = [tf.lite.Optimize.DEFAULT]  # smaller file
    tflite = converter.convert()
    args.export.mkdir(parents=True, exist_ok=True)
    name = "condition_classifier.tflite"
    if args.synthetic:
        name = "smoke_test_" + name  # never ship a synthetic model by mistake
    (args.export / name).write_bytes(tflite)
    (args.export / "labels.txt").write_text("\n".join(LABELS) + "\n")

    # Check that the TFLite file gives the same answers as the Keras model.
    interp = tf.lite.Interpreter(model_content=tflite)
    interp.allocate_tensors()
    inp, outp = interp.get_input_details()[0], interp.get_output_details()[0]
    agree = 0
    for i in range(min(20, len(X))):
        interp.set_tensor(inp["index"], X[i:i + 1].astype(np.float32))
        interp.invoke()
        agree += int(interp.get_tensor(outp["index"]).argmax() ==
                     full.predict(X[i:i + 1].astype(np.float32), verbose=0).argmax())
    print(f"TFLite agrees with Keras on {agree}/{min(20, len(X))} photos")
    print(f"exported {args.export / name} ({len(tflite) / 1e6:.1f} MB)")


if __name__ == "__main__":
    main()
