---
name: python-dev
description: Python guidelines. Use when writing, reviewing or specifying python code. Bypass this skill when the project has its own skill for the same purpose (for example a `writing-python` skill in the repository).
---

# Be idiomatic

Put a special importance on being *idiomatic*, in particular *relative to the current python version used*.
Read that version from the project (`requires-python` in `pyproject.toml`) before calling a construct
invalid, outdated or too new. Don't rely on old best practices and idioms, use modern constructs when
relevant. For example:

- Don't use the "lambdas in dicts" dispatching pattern, use pattern matching instead when available.
- Don't use juxtaposition of strings for text that contains line breaks, use triple quotes instead. A
  long one-line message wrapped to fit the line length is not multiline text: adjacent literals are
  fine there.
- Don't add attributes to a model or ORM instance to carry the extra fields of a response. Return a
  small dataclass, so the shape is declared where it is built.
- When you catch an exception to log it, log the exception itself, with its message and traceback. Log
  less only when its text can hold a secret, and say so in a comment.

# Correctness

Always strive to be correct. That means using the standard, idiomatic constructs of the language and
frameworks you're using. Don't take shortcuts by disabling lints with #noqa. A `noqa` that has to stay
carries its reason on the same line.

# Code placement

Put code where its callers are. A function, class or constant that only tests or test seeding call
(fixtures, factories, seed helpers) lives in the test tree, not in a production module, even when it
is the natural inverse of a production function. Before adding a helper to a production module, check
that production code calls it, and when removing a production caller, check what it leaves test-only.

# Comments

Every comment has to earn its place. Prefer deleting one over writing one that restates the code.

- Explain *why*, not *what*. If the code already says it, the comment shouldn't.
- Say it once. The same rationale spread across a constant, its docstring and its call site is three
  things to keep in sync; put it where the design lives and leave the rest bare.
- State the rule, not today's instances. "Strings for these, doubles for those" goes stale on the next
  addition; the rule that produced the list doesn't.
- Don't name things that get renamed underneath you: sibling constants, DB constraints, migrations,
  test names. State the fact they encode instead, so a rename can't silently falsify the comment.
- No bare measurements or version-specific defaults ("~6x faster", "8 by default"). They rot with
  nobody noticing. Numbers belong in the commit message, where they're dated and carry their setup.
- No predictions ("nothing will need to change once X lands") and no flourish.
- A docstring, a log message and an API description are prose too. When a change widens what the code
  does, the sentence above it must still be true.
- Fewest words that carry the information. Past three lines, ask what earns the length.

What does earn a comment: a non-obvious constraint, a counter-intuitive ordering, an opaque operator,
and "don't simplify this" where the simplification is plausible and expensive.
