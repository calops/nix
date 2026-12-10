---
name: review-branch
description: Review a pull request or branch for correctness, code quality, readability, maintainability, comments, optimization balance, and testing. Propose fixes for the user's own branch or prepare approved inline feedback for someone else's PR.
---

# Review Branch

Review a pull request or branch from an external reviewer's perspective. If the user authored the branch, the goal is to propose a concrete fix for each finding, not to draft review comments. Do not edit the branch unless the user asks. For someone else's branch, the deliverable is review feedback.

## Workflow

```
TARGET → DIFF → FAN OUT → SYNTHESIZE → REPORT → ITERATE
  User's own branch: PROPOSE FIXES
  Someone else's PR: PENDING REVIEW → SUBMIT
```

## 0. Resolve the target

An explicit PR URL or number wins over the current branch. Read the PR metadata, base, head, existing reviews, and existing inline comments so the review uses the right comparison and does not repeat resolved feedback.

Determine whether the user authored the target branch from the request and available PR or branch metadata. Do not assume the user authored it just because it is checked out locally.

For a GitHub PR, use the companion helper to save the complete diff once:

```bash
${SKILL_DIR}/review.sh diff --pr <number-or-url>
```

The command prints JSON containing the diff path. Give that same file to every review subagent.

For a local branch without a PR, detect the merge target:

```bash
BASE=$(git symbolic-ref refs/remotes/origin/HEAD 2>/dev/null | sed 's|refs/remotes/origin/||' \
  || git rev-parse --abbrev-ref origin/HEAD 2>/dev/null | sed 's|origin/||' \
  || echo "main")
```

Save `git diff "$BASE"...HEAD` once. If the diff is empty, exit before fan-out with `No changes against $BASE, nothing to review.`

## 1. Fan out by focus area

Before fan-out, look for review knowledge the repository already holds: `AGENTS.md` or `CLAUDE.md`, and the repository's own skills, including its review skill if it has one. Take domain knowledge only: checklists, invariants, known traps, test rules. Give each subagent the parts that match its focus, as text or as a file and section to read. Do not adopt their workflow: the steps, focus areas and reporting of this skill stay as they are.

If the repository holds a spec or plan for the change, or the PR links one, give it to every subagent as context, not as a waiver. A defect the spec prescribes is still a finding, and the finding says the spec prescribes it, so the comment can address the plan as well as the code.

Dispatch one parallel subagent per focus area. They share the saved diff and no mutable state.

| Focus | Checks |
| --- | --- |
| Correctness | Semantic correctness, contract violations, edge cases, unsafe behavior, and behavioral footguns. |
| Code quality | Proper language and framework idioms, technical best practices, low-level implementation quality, DRY, code placement (no test-only code in production modules), and especially readability: clear naming, straightforward control flow, cohesive functions, explicit data flow, and abstractions that earn their cost. |
| Comments and documentation | Statements that are false or misleading as written, to a reader of the code, an operator reading a log line, or an API consumer (stale enumerations, rename-sensitive references, bare measurements, version-specific defaults included); the same rationale written in several places, naming the one place it should live. Not findings: where a comment sits, an accurate note attached to the wrong function, a missing comment, a wording preference. Load the relevant language skill for its full criteria. |
| Optimization and pragmatism | Avoidable allocation, copying, computation, query cost, concurrency, asymptotic behavior, unjustified complexity, and speculative future-proofing. |
| Testing strategy | Consumer-visible invariants and plausible regressions; no framework tests, mock echoes, combinatorial bloat, or expensive integration coverage where a unit test proves the behavior. |

The code-quality subagent must load the relevant language skills and follow established repository conventions. Look for concrete maintenance costs: obscure state changes, unnecessary indirection or nesting, overly broad responsibilities, and duplicated logic or knowledge that can drift. For DRY findings, identify the repeated rule and how copies can diverge; similar-looking code with different responsibilities is not enough. Prefer a readable local simplification or an existing helper over a new abstraction. Do not report personal style preferences, mechanically extract every repetition, or trade clarity for cleverness.

The testing subagent takes CI's pass/fail at face value and never reruns the unchanged suite. It runs tests only to prove a specific claim, typically that removing a check leaves the suite green. Each such run is scoped to the relevant test files, wrapped in a shell `timeout 60`, and done in its own copy of the checkout. Independent runs go in parallel. A timeout is the result (the suite hangs instead of failing), never a reason to retry.

For code placement, grep the callers of every function, class, method and constant the diff adds to a non-test module, and every one whose last production caller the diff removes. If all callers are tests or test seeding (fixtures, factories, `testing/` helpers), the code belongs in the test tree, and so does anything only it uses. On a stacked branch, judge by the callers at the top of the stack. Framework hooks (serializer `validate_*`, management command methods, settings) are called by name and are not findings.

Keep focus ownership clear: correctness owns behavioral defects; code quality owns implementation clarity, idioms, and duplication; comments and documentation owns prose that is false, misleading, or repeated; optimization owns runtime cost; testing owns coverage strategy. Overlapping evidence should become one finding during synthesis, not duplicate feedback.

Each subagent returns only evidence-backed findings introduced by the diff. Require severity, category, repository-relative file, right-side diff line when available, one-sentence defect, evidence, and a concise fix direction. Also require a short list of notes: facts the author should know that are not defects, such as an operational consequence, a rollout order, or an accepted risk. Existing review comments are context, not findings to repeat.

## 2. Synthesize and verify

Merge duplicate findings and rank them:

```
CRITICAL: must fix before merge; correctness, security, data loss, or behavior that cannot meet the stated contract
MAJOR: should fix or document; maintainability, unjustified design, test scope, or material performance problems
MINOR: useful but non-blocking; comment hygiene, readability, and focused test improvements
```

Read every finding against the code before it is presented. For a duplication claim, put the two pieces side by side and say what each one answers. For a claim that a comment or document is wrong, check that the sentence is false as written, not merely incomplete. Drop or downgrade what does not survive, and count the drops.

For each critical and major finding, also dispatch a fresh subagent with the claim only: file and line, what is wrong, and the failing case, without the reviewer's evidence, verdict, or suggested fix. It returns confirmed or not confirmed, with its trace through the code. Put the trace in the finding. Minor findings get your own reading only.

Run a focused reproduction when another command can prove or disprove a claim. Do not trust subagent severity or suggested fixes blindly.

Keep the subagents' notes, merged and deduplicated; they are not findings and are not ranked.

Keep generic engine concerns separate from schema-specific configuration. A product-specific name in configuration is not an engine leak; product-specific behavior in reusable engine code is.

## 3. Present the complete report first

Show all findings to the user before discussing fixes or drafting comments:

- Number findings globally and sort by severity.
- Include an explicit `No issues found.` under empty severity sections.
- Keep one sentence per finding where possible.
- Include file and right-side line references.
- Say how many findings verification dropped.
- After the findings, add a short `Notes` section with the kept notes, or omit it when there are none.
- End with unresolved decisions that need a human choice, or say there are none.
- Do not use review cards as a substitute for the report.

If every section is clean, state `No issues found, the branch is ready for review.` and stop.

## 4. Iterate one finding at a time

After the complete report, process findings individually in report order.

For every item, show its severity and progress as `MAJOR (2/7)`, then restate the finding and explain the concrete failing case. Show the code concerned without being asked, before any fix or draft: the snippet, and for a duplication the code it duplicates.

Present minor findings by family (for example prose, tests, naming), with a proposed disposition for each family: send, skip, or one grouped comment. The user can skip a whole family at once.

After the findings, offer the report's notes once, as optional comments.

**User's own branch:** Propose a concrete fix for each finding: say what to change and why it addresses the problem. Do not draft or post inline comments, open a pending review, or proceed to step 5. Apply fixes only when the user asks.

**Someone else's PR:**

1. Load `writing-in-my-voice` and draft a concise inline comment.
2. Wait for the user to approve, rewrite, or skip it.
3. Add it to the pending review only when the user explicitly says to send it.
4. Confirm the pending comment URL, then move to the next item.

Normal review comments are one to three sentences. State the problem first, then suggest the fix. Do not include the visible file and line in the prose. A finding that touches two places becomes two inline comments: the explanation in the first, a short reference to it in the second ("Same as ..."). When the fix is a small text change that is complete on its own, add a GitHub `suggestion` block; use `--start-line` for a multi-line range. A skipped finding gets no GitHub comment and still advances the progress count.

Use the helper for approved comments:

```bash
${SKILL_DIR}/review.sh open --pr <number-or-url>
${SKILL_DIR}/review.sh comment --pr <number-or-url> \
  --path path/to/file.py --line 42 --body "Approved comment text"
```

`open` is idempotent. `comment` creates or reuses the current user's pending review. Never create a standalone inline comment when a pending review is intended.

## 5. Review and submit the pending review (someone else's PR only)

Keep the review pending while iterating. Never submit because the last finding was handled.

Inspect the accumulated review:

```bash
${SKILL_DIR}/review.sh status --pr <number-or-url>
```

If `pendingReview.stale` is `true`, stop adding comments. Fetch the new diff and revalidate every existing comment because GitHub marks comments added to an old pending review as outdated too. Get explicit approval before discarding the stale review, opening a new one, and reposting the approved comments at current lines.

Show the user:

- Every pending inline comment.
- The proposed review event: `COMMENT`, `APPROVE`, or `REQUEST_CHANGES`.
- The proposed top-level review body, if any.

Wait for explicit approval. Then submit once:

```bash
${SKILL_DIR}/review.sh submit --pr <number-or-url> --event COMMENT --body "Review body"
```

Use `discard` only with explicit approval:

```bash
${SKILL_DIR}/review.sh discard --pr <number-or-url>
```

## Helper commands

```text
review.sh diff     Save the complete PR diff and print its path.
review.sh open     Create or return the current user's pending review.
review.sh status   Show the pending review and all comments in it.
review.sh comment  Add one line or multiline comment to the pending review.
review.sh submit   Submit the pending review with COMMENT, APPROVE, or REQUEST_CHANGES.
review.sh discard  Delete the pending review without publishing it.
```

Every command accepts `--pr <number-or-url>`. Without it, the helper resolves the PR for the current branch.