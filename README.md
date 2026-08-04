# Avo Skills

> [!IMPORTANT]
> **The skills moved into the gems.** They now ship inside the installed `avo` gem and its add-on gems, so they describe the Avo version your app actually has locked. Install them from your app rather than from here — the catalog in this repository is frozen and no longer updated.

## Install

In your Rails app:

```bash
rails g avo:skills
```

That starts a short interactive installer. It explains each choice as you go and shows you what it will do before writing anything — where the loader goes, which of `.agents/skills`, `.claude/skills`, and `.cursor/skills` should read it, and whether to remove skills left behind by an older install.

It writes one small markdown file. The skills themselves are never copied into your repo: when a task touches Avo, the loader finds the installed gem, checks that it is the version your `Gemfile.lock` names, and reads only the skills that task needs.

They update with the gems — run `bin/rails avo:update`, which bumps avo **and every installed Avo add-on** together rather than core alone.

Full setup: [docs.avohq.io/4.0/agentic-engineering.html](https://docs.avohq.io/4.0/agentic-engineering.html)

## If you installed from this repo before

Remove the old copy. `npx skills add avo-hq/skills` materialized all 35 skills into your project, and a leftover copy can shadow the gem-shipped ones — silently serving instructions written for a different Avo version, which is the whole problem this change fixes.

`rails g avo:skills` finds them and offers to remove them, with **Yes** preselected. Your project and `~/.claude/skills` are asked separately, since that second directory is shared with every other project on your machine. Decline either and it prints the `rm -rf` you would need to do it later.

Installing from this repository again — `npx skills add avo-hq/skills`, or `/plugin marketplace update avo-skills` — brings the frozen catalog back. Use the generator instead.

## Why

A globally-installed skill has no relationship to the Avo version an app has locked. One project on Avo 4 and another on Avo 3 got identical instructions, and nothing told you which one was wrong. Skills that ship inside the gem cannot drift: the version that describes your app is the version you installed.

## Avo 3

Older versions of Avo do not ship skills. If yours predates them the loader says so and stops rather than guessing — run `bin/rails avo:update` to get a version that has them, or use [docs.avohq.io](https://docs.avohq.io) directly in the meantime.

## Contributing

Skills live with the code they document:

| Skills | Repository |
| --- | --- |
| Core Avo | [avo-hq/avo](https://github.com/avo-hq/avo) — `lib/avo/skills/` |
| A paid add-on | That add-on's gem — `lib/avo/<namespace>/skills/` |
