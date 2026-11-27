"""
How it works:
  1. Measure Cosine Similarity between the new point and every training point:
         cosine(A, B) = (A . B) / (||A|| * ||B||)
     (1.0 = exact same direction, 0.0 = completely unrelated)
  2. Pick the top K most similar points (nearest neighbors).
  3. Majority vote among those K neighbors gives the predicted class.
"""
import math

# Tiny toy dataset: (feature_vector, label)
# Example: [action_scenes, comedy_scenes]
data = [
    ([9, 1], "Action"),
    ([8, 2], "Action"),
    ([1, 9], "Comedy"),
    ([2, 8], "Comedy"),
]


def cosine_similarity(a, b):
    dot = sum(x * y for x, y in zip(a, b))               # A . B
    mag_a = math.sqrt(sum(x * x for x in a))             # ||A||
    mag_b = math.sqrt(sum(y * y for y in b))             # ||B||
    return dot / (mag_a * mag_b)


def predict(query, k=3):
    # 1. Find cosine similarity to every training point
    scored = [(cosine_similarity(query, vec), label) for vec, label in data]

    # 2. Sort highest similarity first and pick top k neighbors
    scored.sort(reverse=True)
    top_k = scored[:k]
    print("Top K neighbors:", [(round(sim, 2), lbl) for sim, lbl in top_k])

    # 3. Majority vote
    labels = [lbl for _, lbl in top_k]
    return max(set(labels), key=labels.count)


# Test it
new_movie = [7, 2]
print("New point:", new_movie)
print("Prediction:", predict(new_movie, k=3))
