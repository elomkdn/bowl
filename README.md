# Bowl

A little fish for KDE Plasma 6. Open Claude Code, Codex or OpenCode in a terminal from the
panel, and watch its bowl empty as your subscription quota goes.

![Bowl: the fish in the panel and its popup](preview/bowl.png)

- **The fish**: a little fish swims in its round bowl, in pixel art and the colors of
  [Catppuccin Mocha](https://catppuccin.com/palette). The water is your 5-hour window: 9 rows
  that go down as you use it, teal while more than half is left, then yellow, peach from a
  quarter, and red near the end. It swims and blows bubbles at rest, darts about
  with a trail of bubbles while an agent is at work, lingers near the bottom when a quarter
  is left, falls asleep on the pebbles after half an hour without any, and comes up to the
  surface under the mouse. When the quota runs out, the bowl is dry and it leaps out of it.
  A middle click opens the agent in your terminal, in the last
  project it worked on, with its usual permissions. If it fails at once, the window stays
  open so that you can read why.

  ![The fish at rest, while an agent is at work, under the mouse, with a quarter left, asleep, and at the limit](preview/moods.png)
- **The popup**, on click:
  - one row with the installed agents and an account icon that opens Subscriptions;
  - the agent's recent projects, to start a new session in one or resume its last one
    (the right-click menu lists them too);
  - the agent's limit windows, in the colors of the water, each with a tick for how much of the window has gone by.
    A bar ahead of its tick means you are going faster than the pace, and a warning tells
    you when the quota would run out before the reset;
  - today's tokens, and the last 7 days.
- **Subscriptions only**: Bowl opens the agents' own command-line tools, signed in as
  they are. The terminal it opens for Claude Code leaves out the API key variables of your
  environment. OpenCode runs with whatever it is configured with.

In English and French.

## Subscriptions and accounts

Open **Subscriptions** to see the quota windows of each Claude and Codex account together.
Codex also shows the plan and credit balance when the CLI reports them. OpenCode lists
today's tokens and estimated cost per provider separately, since its local messages
do not identify which subscription account was billed.

**Default account** uses your existing CLI home. **Add account** opens the provider's
own sign-in in your KDE terminal. A named account becomes selectable after sign-in
succeeds and the widget refreshes. You can retry sign-in, cancel an unfinished account setup, or rename a named account.
Selecting an account changes the fish, the recent projects, and the account used for
sessions opened from this widget. Other terminals and already running sessions keep
their account.

With two signed-in profiles you can enable **Switch accounts at 95% usage**. When a
current quota window reaches 95%, Bowl selects an account whose measured windows are
all below 95%. Both readings must be less than 20 minutes old.

Named CLI homes live under `$XDG_DATA_HOME/bowl/accounts` (normally
`~/.local/share/bowl/accounts`), with a private directory per profile. Their sessions
and sign-ins survive widget upgrades. Each profile has its own usage cache.

## Requirements

- Plasma 6 and Python 3, nothing else.
- At least one of these, installed and signed in:
  - [Claude Code](https://github.com/anthropics/claude-code), with a Claude subscription;
  - [Codex](https://github.com/openai/codex), with a ChatGPT account;
  - [OpenCode](https://opencode.ai).

  Only installed agents appear in the popup.

## Install

```sh
git clone https://github.com/elomkdn/bowl.git
cd bowl
./install.sh
```

Then right-click a panel, *Add Widgets…*, **Bowl**.

To update: `git pull`, `./install.sh`, then log out and back in. To remove:
`./install.sh --uninstall`. `./dist.sh` builds `dist/bowl.plasmoid`, a file that
installs offline.

With the packaged widget, run `kpackagetool6 -t Plasma/Applet -i bowl.plasmoid` for
a first installation or use `-u bowl.plasmoid` to upgrade. After an upgrade, log out
and back in to reload the widget.

## How the usage is measured

| Agent | Limits | Tokens |
|---|---|---|
| Claude Code | The 5-hour and 7-day windows of Claude Code's `/usage`, and a model's own window when there is one (in the tooltip of the matching bar) | Claude Code's transcripts, in `~/.claude/projects`, cache reads excluded |
| Codex | The current account's quota windows, read through `codex app-server`. Session records also provide limits and reset times when the live check is unavailable | Codex's sessions, in `~/.codex/sessions` |
| OpenCode | None | OpenCode's database, and today's cost |

Claude's windows come from Anthropic, the way Claude Code's `/usage` gets them, with the
sign-in Claude Code keeps in `~/.claude/.credentials.json`. Reading them uses no quota.
Bowl checks every 5 minutes while Claude Code is in use on this computer, and every
15 minutes otherwise, so that what you do on other devices or on the web shows up too.

Only Claude Code renews its sign-in, when it runs. If it has lapsed, the last windows stay
on show, and the refresh button sends a minimal request to Haiku instead (about 700
tokens, with no session saved), which renews it.

Bowl asks Codex for the account quota every 5 minutes during local activity and every
15 minutes otherwise. The refresh button checks on demand. The widget uses the newest
quota observation from the account check or a local session.

## Privacy

Bowl reads local files and opens the agents' tools. It sends Claude Code's sign-in to
Anthropic to read your windows, plus the Haiku request above when you ask for it.
For Codex, the installed CLI contacts OpenAI using its own sign-in to read rate limits.
Its quota check does not start a conversation. Bowl keeps its state in `~/.cache/bowl`,
readable by you only.

## Limits

It reads the JSON output of the agents' tools, and some of it is undocumented. An update
of one of them can break the display. Tested with Claude Code 2.1.318 on a Pro plan,
Codex 0.166.0, OpenCode 2.2.5 and Plasma 6.8.

## Translations

`po/extract.py` writes `po/template.pot` from the interface. To update a catalog:
`msgmerge --update --no-wrap po/fr.po po/template.pot`. For a new language, copy
`po/fr.po` to `po/<language>.po`, translate it, and add it to `install.sh` and `dist.sh`.

## Not affiliated

Bowl is an independent project. It is not affiliated with, or endorsed by, Anthropic,
OpenAI, the OpenCode project or Catppuccin, whose palette it borrows (MIT). Claude, Claude Code, Codex, ChatGPT and OpenCode belong to
their respective owners.

## License

[GPL-3.0-or-later](LICENSE).
