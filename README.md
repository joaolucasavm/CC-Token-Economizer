<div align="center">

# CC-Token-Economizer

**Make your Claude Code quota last longer, without asking for worse work.**

[![License: MIT](https://img.shields.io/badge/license-MIT-4a4668)](LICENSE)
![Platform: Windows](https://img.shields.io/badge/platform-Windows-4a4668)
![PowerShell 5.1](https://img.shields.io/badge/PowerShell-5.1-4a4668)
![Kit language: Portuguese](https://img.shields.io/badge/kit%20language-Portuguese-4a4668)
[![AI-assisted](https://img.shields.io/badge/AI--assisted-yes-d9a441)](#ai-assisted)

English | [Português](README.pt-BR.md)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/hero-dark.png">
  <img src="docs/images/hero-light.png" alt="Four states of the status bar: on pace, spending too fast, conversation too long, and task finished" width="900">
</picture>

<sub>Real output of the status bar script, with sample numbers. The kit speaks Portuguese.</sub>

</div>

## About

Claude Code quota tends to leak in three places: conversations that grow too long, context explained again in every session, and expensive models doing simple work.

CC-Token-Economizer is a set of rules, agents and hooks for Claude Code on Windows that goes after those three. It keeps a short handoff note for each project, tells you when clearing the conversation is worth it, sends simple tasks to cheaper models, and asks before using an expensive one.

> [!NOTE]
> The rules, agents and messages are written in **Brazilian Portuguese**. The savings have **not been measured yet**, so there is no percentage to promise.

## Contents

- [Why it is different](#why-it-is-different)
- [Features](#features)
- [Getting started](#getting-started)
- [How it works](#how-it-works)
- [What changes on your computer](#what-changes-on-your-computer)
- [Configuration](#configuration)
- [Uninstalling](#uninstalling)
- [Good to know](#good-to-know)
- [Tests](#tests)
- [AI-assisted](#ai-assisted)
- [License](#license)

## Why it is different

Saving tokens here does not mean shorter thinking. It means repeating less context and demanding more from each call.

- **Ambitious prompts.** Agents get a nearly impossible goal. The specialist must aim for "a solution 100 times better and harder to break than the current one". The reviewer must "assume there is a hidden defect" and try to bring the work down. The ambition applies to quality, never to scope.
- **Context, not step-by-step orders.** An agent receives what is wrong, what is already known, the paths, the limits and your decisions. How to solve it is left open, so it can find a better way. The full conversation is never sent along.
- **A memory that informs without commanding.** The handoff note holds goals, facts, decisions and what already failed, in 30 lines at most. Suggestions are labeled as suggestions, and if the note and the code disagree, the code wins.
- **`/clear` only when it pays off.** Clearing too early costs tokens too, because the new session reads everything again. In the middle of a long task, Claude recommends it only when a part is finished, the note is enough, and the next part needs little of what was already read.
- **Stuck agents say so.** After two failed attempts at the same problem, an agent stops and returns `BLOQUEADO` (blocked), with what it tried, the error and what it needs.
- **Scripts back up the instructions.** A model can forget a rule. Hooks deliver the note, ask for updates, request your approval and run your tests.

The prompts are open to read in [`arquivos/agents`](arquivos/agents), and the rules in [`arquivos/bloco-claude-md.md`](arquivos/bloco-claude-md.md). Quotes above are translated from Portuguese.

## Features

- **Handoff between sessions.** Claude keeps `PASSAGEM.md` in the project root. Type `/clear`, then "continue", and the new session picks up from the note.
- **Status bar.** Shows the model, conversation size, 5-hour usage, weekly usage, and whether you are spending faster than the week allows.
- **Agents by price.** Four agents, each with a job and a model:

  | Agent | Job | Model |
  |---|---|---|
  | `eco-batedor` | Find things in the code | Haiku |
  | `eco-verificador` | Run tests, builds and linters | Sonnet |
  | `eco-revisor` | Review an important delivery | Sonnet |
  | `eco-especialista` | Solve a hard, isolated problem | Opus, only with your approval |

- **Test gate.** Register a test command for a project and Claude cannot quietly finish while it fails. After 3 attempts to fix it, the turn ends with a clear "not ready" warning.
- **Usage log.** The tokens spent by each agent go to `agentes.csv`, which opens in Excel.

## Getting started

### Requirements

- Windows, with the PowerShell 5.1 it already includes
- [Claude Code](https://code.claude.com/docs) 2.1.261 or later
- Git is optional

### Install

1. Click **Code**, then **Download ZIP**, and extract the whole folder.
2. Double-click `INSTALAR.cmd`.
3. Close and reopen Claude Code.

Or from a terminal:

```powershell
git clone https://github.com/joaolucasavm/CC-Token-Economizer
cd CC-Token-Economizer
.\INSTALAR.cmd
```

To update, get the new version and run `INSTALAR.cmd` again. Your changes to `config.json` and `settings.json` are kept.

If your model has a 200K context window, also change the [two warning thresholds](#configuration).

## How it works

```mermaid
flowchart TD
    A["New session<br/>a hook delivers the handoff note"] --> B["Work"]
    B -->|"needs an agent"| C{"Expensive model?"}
    C -->|"no"| B
    C -->|"yes"| D["You approve or refuse"]
    D --> B
    B -->|"Claude is about to stop"| E["Stop hooks<br/>project test, note and conversation size"]
    E -->|"test fails, up to 3 times"| B
    E -->|"note is out of date"| G["Claude updates the note"]
    E -->|"all good"| H["Turn ends"]
    G --> H
    H -->|"task finished: /clear"| A
```

```
instalar.ps1              install, update and uninstall
arquivos/                 what gets installed
  bloco-claude-md.md      the rules added to your global CLAUDE.md
  agents/                 the four agents
  skills/passagem/        how the handoff note is written
  *.ps1                   hooks, status bar and shared functions
testes/testar-kit.ps1     tests for the installer and the hooks
```

## What changes on your computer

Everything goes into your Claude Code folder, `C:\Users\<you>\.claude`, or the one set in `CLAUDE_CONFIG_DIR`. It applies to **all your projects**, and the installer makes a backup first.

| Where | Change |
|---|---|
| `CLAUDE.md` | Adds one block, between `economia:inicio` and `economia:fim` markers |
| `settings.json` | Adds the hooks and **replaces your status bar** |
| `settings.json` | Blocks the built-in `Explore` and `fork` agents |
| `settings.json` | Uses Sonnet for agents with no model of their own, and stops agents from creating other agents |
| `settings.json` | Sends command output above 10,000 characters to a file |
| `agents`, `skills`, `economia` | Adds the four agents, the `passagem` skill and the scripts |

Claude also behaves differently: shorter answers, a request to `/clear` between tasks, and agents used on its own initiative. In your projects it may create `PASSAGEM.md` and `tarefas.json`, and record costly mistakes in the project's `CLAUDE.md`. In Git projects, `PASSAGEM.md` is kept out of commits unless it is already tracked.

The kit's scripts run locally and send no data anywhere.

## Configuration

Edit `.claude\economia\config.json`:

| Option | Default | Meaning |
|---|---|---|
| `reservaPorDia` | 14 | Percentage of the week kept for each day until the reset |
| `avaliarClear` | 200000 | Tokens before Claude starts considering `/clear` |
| `avisoConversa` | 300000 | Tokens before the "time to wrap up" warning |
| `passagemACada` | 100000 | Tokens without a note update before Claude is reminded |
| `conversaFria` | 50000 | Minimum size for the expired cache warning |
| `maximoOrdem` | 6000 | Characters in an agent prompt before it is sent back once |
| `testeLimite` | 120 | Seconds a test may take, up to 130 |
| `testeVezes` | 3 | Attempts to fix a failing test |

The defaults assume a **1M context window**. With 200K, the two size warnings never appear, so use lower values:

```json
"avaliarClear": 100000,
"avisoConversa": 150000,
```

To register a project test, accept the command Claude suggests or create `.claude\economia\projetos.json`:

```json
{
  "C:/projects/my-site": "npm test"
}
```

The command is never read from the repository, so a downloaded project cannot use this to run something by itself.

## Uninstalling

Double-click `REMOVER.cmd`, then close and reopen Claude Code.

Your previous status bar and settings come back, along with any agent or skill of yours that had the same name. Settings you changed after installing are kept, but edits made inside the kit's own block or files are not. Backups, `config.json`, `projetos.json` and the usage log stay in the `economia` folder, and notes created in your projects stay where they are.

## Good to know

- **Not measured yet.** Neither the savings nor the effect of the ambitious prompts on quality has been measured.
- **Rules are still instructions.** The hooks cover the essentials, but Claude can miss the rest.
- **Usage numbers depend on your plan.** The 5-hour and weekly figures appear only when Claude Code provides them.
- **Notes expire.** A new session receives `PASSAGEM.md` only if it changed in the last 14 days, and only its first 3,000 characters.
- **It reads Claude Code's local history.** A Claude Code update can change that format and require a fix here.
- **Tested on** Windows PowerShell 5.1, in temporary profiles. The hooks come from a private version in use with Claude Code 2.1.358, but this public package has not been tried on a second computer yet.

## Tests

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File testes\testar-kit.ps1
```

The 43 checks install, update and remove the kit in temporary folders, and never touch your `.claude`. They cover accented paths, broken settings, interrupted removal and each hook.

## AI-assisted

I did not build this alone. The problem, the rules and the product decisions are mine. The code, the tests and the documentation were written with Claude Code, under my direction. An AI agent also reviewed the installer, and the seven problems it found were fixed before publishing.

## License

[MIT](LICENSE). Made by [João Lucas](https://github.com/joaolucasavm).

This project is not affiliated with or endorsed by Anthropic. Claude and Claude Code are named only to identify the tool it works with.
