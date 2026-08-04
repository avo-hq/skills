# Avo Skills

> [!IMPORTANT]
> **The skills moved into the gems.** They now ship inside the installed `avo` gem and its add-on gems, so they describe the Avo version your app actually has locked. Install them from your app rather than from here — the catalog in this repository is frozen and no longer updated.

## Install

In your Rails app:

```bash
rails g avo:skills
```

The installer takes it from there. Full setup: [docs.avohq.io/4.0/agentic-engineering.html](https://docs.avohq.io/4.0/agentic-engineering.html)

## Why

A globally-installed skill has no relationship to the Avo version an app has locked. One project on Avo 4 and another on Avo 3 got identical instructions, and nothing told you which one was wrong. Skills that ship inside the gem cannot drift: the version that describes your app is the version you installed.

## Avo 3

Older versions of Avo do not ship skills. If yours predates them the loader says so and stops rather than guessing — run `bin/rails avo:update` to get a version that has them, or use [docs.avohq.io](https://docs.avohq.io) directly in the meantime.
