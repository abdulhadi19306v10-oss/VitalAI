"""
How it works:
  Uses Bayes' Theorem assuming features (words) are independent:
      P(Class | Words)  ∝  P(Class) * P(w1 | Class) * P(w2 | Class) * ...

  We use log() so multiplying tiny numbers doesn't become 0 (underflow),
  and +1 (Laplace Smoothing) so an unseen word never gives probability 0.
"""
import math

# Tiny toy dataset: (words, label)
data = [
    (["free", "money", "win"], "Spam"),
    (["free", "offer", "now"], "Spam"),
    (["hello", "friend", "lunch"], "Normal"),
    (["meeting", "project", "today"], "Normal"),
]

# Build vocabulary (all unique words)
vocab = {word for words, _ in data for word in words}
classes = ["Spam", "Normal"]


def predict(new_words):
    best_class, best_score = None, -math.inf

    for c in classes:
        docs_in_c = [words for words, label in data if label == c]
        all_words_in_c = [w for words in docs_in_c for w in words]

        # 1. Prior: P(c) = docs in class c / total docs
        score = math.log(len(docs_in_c) / len(data))

        # 2. Likelihood for each word (with +1 Laplace smoothing)
        for w in new_words:
            word_count = all_words_in_c.count(w)
            prob = (word_count + 1) / (len(all_words_in_c) + len(vocab))
            score += math.log(prob)

        print(f"  {c:6s} log-score = {score:.2f}")
        if score > best_score:
            best_class, best_score = c, score

    return best_class


# Test it
test_msg = ["free", "meeting", "money"]
print("Message:", test_msg)
print("Prediction:", predict(test_msg))
