# Model card: BookSwap condition classifier (draft, P2)

| | |
|---|---|
| Task | Predict the condition of a used textbook from a photo: Like New, Good or Fair |
| Model | MobileNetV2 (ImageNet weights, frozen) + trained dropout/softmax head; TFLite, on-device |
| Input | One RGB photo, resized to 224x224; the model rescales pixels itself |
| Output | Probabilities for Like New / Good / Fair; the seller can always change the value |
| Training data | Photos of the team's and friends' textbooks (with consent), 3 per book. Size: TODO |
| Labels | Like New: no visible marks. Good: light wear, no writing. Fair: writing/highlighting or damaged cover. Two labellers; agreement: TODO % |
| Evaluation | Grouped 5-fold CV by book, 5 random seeds, macro-F1 and accuracy, mean ± 95% CI (t-interval) and 1000x bootstrap over books |
| Baseline | Always the most frequent class |
| Results | TODO: paste `ml/track_a/results/results.md` |
| Intended use | A suggestion in the listing form, to save the seller time |
| Not for | Deciding prices alone, or judging books from other sources (shop photos) |
| Known limits | Small dataset; photos taken by us (similar light and backgrounds); writing inside the book may not be visible on the chosen pages |
| Privacy | No people in photos; names covered; EXIF removed; photos not in git and never sent to AI services |
