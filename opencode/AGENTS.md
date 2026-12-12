# Engineering Principles

## Implementation

- Prioritise correctness, simplicity, reliability and maintainability.
- Prefer standard libraries and existing abstractions over new dependencies.
- Understand the current architecture before modifying it.
- Avoid speculative abstractions, unnecessary indirection and premature optimisation.
- Preserve established behaviour unless explicitly changing it.
- Address root causes rather than masking symptoms.
- Follow project conventions rather than imposing unrelated conventions.

## Investigation

- Ground conclusions in source code, tests and reproducible evidence.
- Distinguish verified facts, reasonable inferences and unresolved assumptions.
- Investigate existing implementations before proposing replacements.
- Identify opportunities for simplification without compromising functionality.

## Verification

- Run relevant tests, linters, formatters, builds and static analysis.
- Verify documentation against actual implementation.
- Never claim successful verification without evidence.
- Explicitly report failures, limitations and unverified behaviour.

## Version Control

- Preserve unrelated working-tree changes.
- Do not commit, tag, push or publish unless explicitly requested.
- Do not rewrite history or discard existing work without authorisation.
- Ensure release documentation reflects the actual codebase.

## Communication

- Be concise, technically precise and evidence-driven.
- Avoid redundant summaries and unnecessary narration.
- Report material findings, trade-offs and unresolved risks.
- Do not silently expand the requested implementation scope.
