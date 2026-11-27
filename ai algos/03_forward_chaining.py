"""
How it works (Data-Driven Reasoning):
  1. Start with a set of known facts (Working Memory).
  2. Check every IF -> THEN rule:
     If all IF conditions are already in facts, add the THEN conclusion.
  3. Repeat until no new facts can be added (Fixpoint).
"""

# Known starting facts (Working Memory)
facts = {"A", "B"}

# Rules as: (IF conditions set, THEN conclusion)
rules = [
    ({"A", "B"}, "C"),   # Rule 1: IF A and B -> THEN C
    ({"C"}, "D"),        # Rule 2: IF C       -> THEN D  (multi-hop!)
    ({"D", "E"}, "F"),   # Rule 3: IF D and E -> THEN F  (won't fire, E missing)
]

# Forward-chaining loop
changed = True
while changed:
    changed = False
    for conditions, conclusion in rules:
        if conditions.issubset(facts) and conclusion not in facts:
            facts.add(conclusion)
            print(f"Fired: IF {conditions} -> added '{conclusion}'")
            changed = True

print("Final derived facts:", sorted(facts))
