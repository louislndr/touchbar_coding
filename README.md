# Touch Bar Coding

A Touch Bar for Claude Code and Codex that looks like your terminal. See what every agent is doing, answer
its questions and check your usage limits, even while you're in another app.

![Every agent on one bar](docs/bar/all.png)

![One agent](docs/bar/one.png)

![A permission request](docs/bar/asking.png)

- **All your agents at once**, each with its task, what it's working on and whether it needs you
- **Answer from the Touch Bar**: yes, no, or the choices on screen
- **Usage left** for Claude and Codex, and the permission mode, one tap to change it
- **150 mascot animations**, some of them very rare ([see them all](#every-animation))

## Install

You need a MacBook Pro with a Touch Bar, Terminal.app, and Xcode's command line tools (`xcode-select --install`).

    ./install.sh      # build, install in ~/Applications, connect to Claude Code
    ./uninstall.sh    # undo all of it

Then allow Touch Bar Coding in **System Settings > Privacy & Security > Accessibility** and restart Claude Code.
Codex needs no setup. After a rebuild, macOS may ask for this again: remove Touch Bar Coding from the list and add
it back. It may be listed as ClaudeBar, its old name, which the files inside still use.

## One agent

Everything has a fixed place, so nothing moves around:

```
esc  all  mascot  status (time · tokens)  project          no  yes   usage left
                  what it's doing                                    mode
```

| When the agent is | You see | Buttons |
|---|---|---|
| Working | Its own status line ("Incubating… 2m 40s · ↓ 8.5k tokens") and the step it's on | |
| Asking permission | The command or file | No, Yes, and "don't ask again" when offered |
| Asking a question | The question | The choices on screen |
| Finished with a yes-or-no question | The question | no, yes |
| Done | The time, files changed, commands run, and how the answer starts | |

The right corner shows how much of your 5-hour and weekly limits is left (Claude Pro and Max, or Codex),
with the time until it starts over when you're at 20% or less. Below it is the permission mode. Tap to go to
the next one, from least to most allowed:

| Color | Claude Code | Codex |
|---|---|---|
| Blue: changes nothing | plan | Read Only |
| Green: asks first | manual | Ask for approval |
| Yellow: edits files | accept edits | |
| Orange: decides itself | auto | Approve for me |
| Moving rainbow: never asks | bypass | Full Access |

To have bypass mode among the choices, start Claude with `claude --allow-dangerously-skip-permissions`. It
never asks before anything, so only use it on code that's backed up.

## Several agents

With more than one agent, there's a small grid next to esc. It has a tile per agent in the color of its state.
Tap it to switch between one agent and all of them.

| Color | State |
|---|---|
| Gray | Ready |
| Blue | Working |
| Yellow | Needs you |
| Green | Done |
| Red | Failed |

- Each card says the task (Editing, Testing, Pushing…) and below it what exactly.
- Agents stay in the order you opened them. The same project stays together and is numbered: `shop #1`, `shop #2`.
- `+3` means three subagents are helping.
- The one you're on has a white frame. Tap a card to open that agent, on the bar and on screen.

In Terminal, the single view follows the tab in front. In other apps, it shows the agent that needs you, or else
the one that's working. The highlighted answer is sent in the background. Other answers can switch to Terminal for
a moment and bring you back. Music and Spotify keep their own Touch Bar until an agent needs you. To only see
Touch Bar Coding in Terminal, turn off *Show in Every App* in the menu bar icon.

## Good to know

- Buttons check the screen again when you tap, and do nothing if the prompt changed.
- **yes** and **no** type the answer, and only send it if nothing else is in the prompt. Drafts are never
  sent. If you were typing when a prompt came up, your text is stashed first (⌃S).
- Commands that match common risky patterns (`rm -rf`, `sudo`, force push...) get a warning. It's a hint, not a
  safety check: always read the command.
- The bar has its own esc key, because it covers the system one. It stays hidden until Touch Bar Coding has
  Accessibility access, so you never lose Esc.
- Works with Terminal.app only. It uses private Touch Bar APIs, so a macOS update could break it.

## How it works

Claude Code hooks run `claudebar-hook`, which sends a short summary of each event to the app over a local socket.
Codex is followed through its screen and session files. The app also reads the visible text of your agents'
Terminal tabs to find the status line, the mode and any choices, and their session files for what you last asked.
Nothing leaves your Mac. It only saves its own settings, the last known usage, and which project each agent
is in. It doesn't watch your keyboard, and the helper never answers or blocks anything itself.

| | |
|---|---|
| `Hook/` | The helper that Claude Code runs on each event |
| `Sources/Screen.swift` | Reads the terminal's text |
| `Sources/Session.swift` | What's known about each agent |
| `Sources/Overview.swift`, `BarView.swift` | What's on the bar |
| `Sources/Mascot.swift`, `Specials.swift` | The animations |
| `Tests/` | Run with `./test.sh` |

If a new version of Claude Code changes its layout, add an example to `Tests/main.swift`.

`./build.sh && ./demo.py` shows every state without an agent. `./gallery.sh` shows the animations on a local web
page, and `./gifs.py` makes the ones below again.

## Every animation

The mascot acts out what the agent is doing. Each animation belongs to one situation. The rarer ones play once,
then a common one takes over. With all agents on the bar, each task always has the same common animation.

<!-- animations -->

### Thinking

While it's working out what to do.

<table>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/thinking-01-ponder-dots.gif" width="128" alt="Ponder + dots"><br>Ponder + dots</td><td align="center" valign="top" width="150"><img src="docs/animations/thinking-02-scratch-dots.gif" width="128" alt="Scratch + dots"><br>Scratch + dots</td><td align="center" valign="top" width="150"><img src="docs/animations/thinking-03-pace.gif" width="128" alt="Pace"><br>Pace</td><td align="center" valign="top" width="150"><img src="docs/animations/thinking-04-gaze-dots.gif" width="128" alt="Gaze + dots"><br>Gaze + dots</td><td align="center" valign="top" width="150"><img src="docs/animations/thinking-05-ponder-bulb.gif" width="128" alt="Ponder + bulb"><br>Ponder + bulb</td></tr>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/thinking-06-ponder-list.gif" width="128" alt="Ponder + list"><br>Ponder + list</td><td align="center" valign="top" width="150"><img src="docs/animations/thinking-07-tap-foot-dots.gif" width="128" alt="Tap foot + dots"><br>Tap foot + dots</td><td align="center" valign="top" width="150"><img src="docs/animations/thinking-08-peek.gif" width="128" alt="Peek"><br>Peek</td><td align="center" valign="top" width="150"><img src="docs/animations/thinking-09-spin-dots.gif" width="128" alt="Spin + dots"><br>Spin + dots</td><td align="center" valign="top" width="150"><img src="docs/animations/thinking-10-float-dots.gif" width="128" alt="Float + dots"><br>Float + dots<br><sub>uncommon, 1 in 4</sub></td></tr>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/thinking-11-handstand.gif" width="128" alt="Handstand"><br>Handstand<br><sub>uncommon, 1 in 4</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/thinking-12-butterfly.gif" width="128" alt="Butterfly"><br>Butterfly<br><sub>uncommon, 1 in 4</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/thinking-13-chess.gif" width="128" alt="Chess"><br>Chess<br><sub>uncommon, 1 in 4</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/thinking-14-frozen.gif" width="128" alt="Frozen"><br>Frozen<br><sub>legendary, 1 in 300</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/thinking-15-big-bang.gif" width="128" alt="Big bang"><br>Big bang<br><sub>mythic, 1 in 1,000</sub></td></tr>
</table>

### Running a command

Any other command.

<table>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/running-a-command-01-type-laptop.gif" width="128" alt="Type + laptop"><br>Type + laptop</td><td align="center" valign="top" width="150"><img src="docs/animations/running-a-command-02-jog-sweat.gif" width="128" alt="Jog + sweat"><br>Jog + sweat</td><td align="center" valign="top" width="150"><img src="docs/animations/running-a-command-03-push-gear.gif" width="128" alt="Push + gear"><br>Push + gear</td><td align="center" valign="top" width="150"><img src="docs/animations/running-a-command-04-tiptoe-rocket.gif" width="128" alt="Tiptoe + rocket"><br>Tiptoe + rocket<br><sub>uncommon, 1 in 4</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/running-a-command-05-handstand-code.gif" width="128" alt="Handstand + code"><br>Handstand + code<br><sub>uncommon, 1 in 4</sub></td></tr>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/running-a-command-06-type-laptop-goggles.gif" width="128" alt="Type + laptop + goggles"><br>Type + laptop + goggles<br><sub>uncommon, 1 in 4</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/running-a-command-07-popcorn.gif" width="128" alt="Popcorn"><br>Popcorn<br><sub>uncommon, 1 in 4</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/running-a-command-08-jump-rope.gif" width="128" alt="Jump rope"><br>Jump rope<br><sub>uncommon, 1 in 4</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/running-a-command-09-skater.gif" width="128" alt="Skater"><br>Skater<br><sub>rare, 1 in 20</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/running-a-command-10-drummer.gif" width="128" alt="Drummer"><br>Drummer<br><sub>rare, 1 in 20</sub></td></tr>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/running-a-command-11-the-matrix.gif" width="128" alt="The Matrix"><br>The Matrix<br><sub>epic, 1 in 75</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/running-a-command-12-cheat-code.gif" width="128" alt="Cheat code"><br>Cheat code<br><sub>secret, 1 in 3,000</sub></td></tr>
</table>

### Testing

Commands that test or lint.

<table>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/testing-01-nod-list.gif" width="128" alt="Nod + list"><br>Nod + list</td><td align="center" valign="top" width="150"><img src="docs/animations/testing-02-scribble-list.gif" width="128" alt="Scribble + list"><br>Scribble + list</td><td align="center" valign="top" width="150"><img src="docs/animations/testing-03-inspect-tube-goggles.gif" width="128" alt="Inspect + tube + goggles"><br>Inspect + tube + goggles<br><sub>uncommon, 1 in 4</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/testing-04-bee-attack.gif" width="128" alt="Bee attack"><br>Bee attack<br><sub>rare, 1 in 20</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/testing-05-boxing.gif" width="128" alt="Boxing"><br>Boxing<br><sub>epic, 1 in 75</sub></td></tr>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/testing-06-space-invaders.gif" width="128" alt="Space invaders"><br>Space invaders<br><sub>epic, 1 in 75</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/testing-07-saber-duel.gif" width="128" alt="Saber duel"><br>Saber duel<br><sub>legendary, 1 in 300</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/testing-08-glitch.gif" width="128" alt="Glitch"><br>Glitch<br><sub>mythic, 1 in 1,000</sub></td></tr>
</table>

### Building

Commands that build or install.

<table>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/building-01-pound-hammer-hard-hat.gif" width="128" alt="Pound + hammer + hard hat"><br>Pound + hammer + hard hat</td><td align="center" valign="top" width="150"><img src="docs/animations/building-02-pound-wrench-hard-hat.gif" width="128" alt="Pound + wrench + hard hat"><br>Pound + wrench + hard hat</td><td align="center" valign="top" width="150"><img src="docs/animations/building-03-march-blocks-hard-hat.gif" width="128" alt="March + blocks + hard hat"><br>March + blocks + hard hat</td><td align="center" valign="top" width="150"><img src="docs/animations/building-04-nod-gear-hard-hat.gif" width="128" alt="Nod + gear + hard hat"><br>Nod + gear + hard hat</td><td align="center" valign="top" width="150"><img src="docs/animations/building-05-weightlifter.gif" width="128" alt="Weightlifter"><br>Weightlifter<br><sub>uncommon, 1 in 4</sub></td></tr>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/building-06-chef.gif" width="128" alt="Chef"><br>Chef<br><sub>rare, 1 in 20</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/building-07-city-stomp.gif" width="128" alt="City stomp"><br>City stomp<br><sub>legendary, 1 in 300</sub></td></tr>
</table>

### Git

Commits, pushes and other git commands.

<table>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/git-01-walk-box.gif" width="128" alt="Walk + box"><br>Walk + box</td><td align="center" valign="top" width="150"><img src="docs/animations/git-02-jog-box.gif" width="128" alt="Jog + box"><br>Jog + box</td><td align="center" valign="top" width="150"><img src="docs/animations/git-03-push-box.gif" width="128" alt="Push + box"><br>Push + box</td><td align="center" valign="top" width="150"><img src="docs/animations/git-04-jump-rocket.gif" width="128" alt="Jump + rocket"><br>Jump + rocket<br><sub>uncommon, 1 in 4</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/git-05-race-car.gif" width="128" alt="Race car"><br>Race car<br><sub>rare, 1 in 20</sub></td></tr>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/git-06-jetpack.gif" width="128" alt="Jetpack"><br>Jetpack<br><sub>epic, 1 in 75</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/git-07-tightrope.gif" width="128" alt="Tightrope"><br>Tightrope<br><sub>epic, 1 in 75</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/git-08-portals.gif" width="128" alt="Portals"><br>Portals<br><sub>legendary, 1 in 300</sub></td></tr>
</table>

### Editing

Writing or changing files.

<table>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/editing-01-scribble-pencil.gif" width="128" alt="Scribble + pencil"><br>Scribble + pencil</td><td align="center" valign="top" width="150"><img src="docs/animations/editing-02-type-laptop-code.gif" width="128" alt="Type + laptop + code"><br>Type + laptop + code</td><td align="center" valign="top" width="150"><img src="docs/animations/editing-03-scribble-brush.gif" width="128" alt="Scribble + brush"><br>Scribble + brush</td><td align="center" valign="top" width="150"><img src="docs/animations/editing-04-type-laptop-headphones-note.gif" width="128" alt="Type + laptop + headphones + note"><br>Type + laptop + headphones + note</td><td align="center" valign="top" width="150"><img src="docs/animations/editing-05-wizard.gif" width="128" alt="Wizard"><br>Wizard<br><sub>rare, 1 in 20</sub></td></tr>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/editing-06-painter.gif" width="128" alt="Painter"><br>Painter<br><sub>rare, 1 in 20</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/editing-07-ninja.gif" width="128" alt="Ninja"><br>Ninja<br><sub>epic, 1 in 75</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/editing-08-dj.gif" width="128" alt="DJ"><br>DJ<br><sub>epic, 1 in 75</sub></td></tr>
</table>

### Reading

Opening a file.

<table>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/reading-01-read-book.gif" width="128" alt="Read + book"><br>Read + book</td><td align="center" valign="top" width="150"><img src="docs/animations/reading-02-read-book-headphones.gif" width="128" alt="Read + book + headphones"><br>Read + book + headphones</td><td align="center" valign="top" width="150"><img src="docs/animations/reading-03-sip-book.gif" width="128" alt="Sip + book"><br>Sip + book</td><td align="center" valign="top" width="150"><img src="docs/animations/reading-04-autumn.gif" width="128" alt="Autumn"><br>Autumn<br><sub>rare, 1 in 20</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/reading-05-deep-sea.gif" width="128" alt="Deep sea"><br>Deep sea<br><sub>epic, 1 in 75</sub></td></tr>
</table>

### Searching

Looking through files.

<table>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/searching-01-scan-magnifier.gif" width="128" alt="Scan + magnifier"><br>Scan + magnifier</td><td align="center" valign="top" width="150"><img src="docs/animations/searching-02-inspect-magnifier.gif" width="128" alt="Inspect + magnifier"><br>Inspect + magnifier</td><td align="center" valign="top" width="150"><img src="docs/animations/searching-03-tiptoe-look-light.gif" width="128" alt="Tiptoe look + light"><br>Tiptoe look + light</td><td align="center" valign="top" width="150"><img src="docs/animations/searching-04-scan-light.gif" width="128" alt="Scan + light"><br>Scan + light</td><td align="center" valign="top" width="150"><img src="docs/animations/searching-05-gone-fishing.gif" width="128" alt="Gone fishing"><br>Gone fishing<br><sub>rare, 1 in 20</sub></td></tr>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/searching-06-pirate.gif" width="128" alt="Pirate"><br>Pirate<br><sub>rare, 1 in 20</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/searching-07-detective.gif" width="128" alt="Detective"><br>Detective<br><sub>rare, 1 in 20</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/searching-08-pac-man.gif" width="128" alt="Pac-Man"><br>Pac-Man<br><sub>legendary, 1 in 300</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/searching-09-kraken.gif" width="128" alt="Kraken"><br>Kraken<br><sub>mythic, 1 in 1,000</sub></td></tr>
</table>

### On the web

Searching or opening pages.

<table>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/on-the-web-01-inspect-globe.gif" width="128" alt="Inspect + globe"><br>Inspect + globe</td><td align="center" valign="top" width="150"><img src="docs/animations/on-the-web-02-walk-globe.gif" width="128" alt="Walk + globe"><br>Walk + globe</td><td align="center" valign="top" width="150"><img src="docs/animations/on-the-web-03-gaze-dish.gif" width="128" alt="Gaze + dish"><br>Gaze + dish<br><sub>uncommon, 1 in 4</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/on-the-web-04-astronaut.gif" width="128" alt="Astronaut"><br>Astronaut<br><sub>rare, 1 in 20</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/on-the-web-05-telescope.gif" width="128" alt="Telescope"><br>Telescope<br><sub>rare, 1 in 20</sub></td></tr>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/on-the-web-06-surfs-up.gif" width="128" alt="Surf's up"><br>Surf's up<br><sub>epic, 1 in 75</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/on-the-web-07-teleport.gif" width="128" alt="Teleport"><br>Teleport<br><sub>legendary, 1 in 300</sub></td></tr>
</table>

### Subagents

Handing work to other agents.

<table>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/subagents-01-march-flag.gif" width="128" alt="March + flag"><br>March + flag</td><td align="center" valign="top" width="150"><img src="docs/animations/subagents-02-march-team.gif" width="128" alt="March + team"><br>March + team</td><td align="center" valign="top" width="150"><img src="docs/animations/subagents-03-wave-team.gif" width="128" alt="Wave + team"><br>Wave + team</td><td align="center" valign="top" width="150"><img src="docs/animations/subagents-04-walk-team.gif" width="128" alt="Walk + team"><br>Walk + team</td><td align="center" valign="top" width="150"><img src="docs/animations/subagents-05-paper-plane.gif" width="128" alt="Paper plane"><br>Paper plane<br><sub>uncommon, 1 in 4</sub></td></tr>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/subagents-06-train.gif" width="128" alt="Train"><br>Train<br><sub>epic, 1 in 75</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/subagents-07-clone-army.gif" width="128" alt="Clone army"><br>Clone army<br><sub>legendary, 1 in 300</sub></td></tr>
</table>

### Other tools

Anything else, like connectors.

<table>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/other-tools-01-pound-wrench.gif" width="128" alt="Pound + wrench"><br>Pound + wrench</td><td align="center" valign="top" width="150"><img src="docs/animations/other-tools-02-nod-gear.gif" width="128" alt="Nod + gear"><br>Nod + gear</td><td align="center" valign="top" width="150"><img src="docs/animations/other-tools-03-snake.gif" width="128" alt="Snake"><br>Snake<br><sub>epic, 1 in 75</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/other-tools-04-unicorn.gif" width="128" alt="Unicorn"><br>Unicorn<br><sub>mythic, 1 in 1,000</sub></td></tr>
</table>

### Compacting

Shrinking the conversation.

<table>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/compacting-01-press-box.gif" width="128" alt="Press + box"><br>Press + box</td><td align="center" valign="top" width="150"><img src="docs/animations/compacting-02-press-box-hard-hat.gif" width="128" alt="Press + box + hard hat"><br>Press + box + hard hat</td><td align="center" valign="top" width="150"><img src="docs/animations/compacting-03-time-machine.gif" width="128" alt="Time machine"><br>Time machine<br><sub>epic, 1 in 75</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/compacting-04-tetris.gif" width="128" alt="Tetris"><br>Tetris<br><sub>epic, 1 in 75</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/compacting-05-black-hole.gif" width="128" alt="Black hole"><br>Black hole<br><sub>legendary, 1 in 300</sub></td></tr>
</table>

### Needs you

A question or permission.

<table>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/needs-you-01-wave-question.gif" width="128" alt="Wave + question"><br>Wave + question</td><td align="center" valign="top" width="150"><img src="docs/animations/needs-you-02-hop.gif" width="128" alt="Hop"><br>Hop</td><td align="center" valign="top" width="150"><img src="docs/animations/needs-you-03-tiptoe-bell.gif" width="128" alt="Tiptoe + bell"><br>Tiptoe + bell</td><td align="center" valign="top" width="150"><img src="docs/animations/needs-you-04-wave-flag.gif" width="128" alt="Wave + flag"><br>Wave + flag</td><td align="center" valign="top" width="150"><img src="docs/animations/needs-you-05-hop-question.gif" width="128" alt="Hop + question"><br>Hop + question</td></tr>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/needs-you-06-megaphone.gif" width="128" alt="Megaphone"><br>Megaphone<br><sub>uncommon, 1 in 4</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/needs-you-07-mail.gif" width="128" alt="Mail"><br>Mail<br><sub>rare, 1 in 20</sub></td></tr>
</table>

### Careful

A command that can delete or overwrite.

<table>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/careful-01-halt-sign.gif" width="128" alt="Halt + sign"><br>Halt + sign</td><td align="center" valign="top" width="150"><img src="docs/animations/careful-02-shake-sign.gif" width="128" alt="Shake + sign"><br>Shake + sign</td><td align="center" valign="top" width="150"><img src="docs/animations/careful-03-halt-siren.gif" width="128" alt="Halt + siren"><br>Halt + siren</td><td align="center" valign="top" width="150"><img src="docs/animations/careful-04-shake-sign-siren.gif" width="128" alt="Shake + sign + siren"><br>Shake + sign + siren</td><td align="center" valign="top" width="150"><img src="docs/animations/careful-05-thunderstorm.gif" width="128" alt="Thunderstorm"><br>Thunderstorm<br><sub>epic, 1 in 75</sub></td></tr>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/careful-06-dragon.gif" width="128" alt="Dragon"><br>Dragon<br><sub>legendary, 1 in 300</sub></td></tr>
</table>

### Done

For about ten seconds.

<table>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/done-01-backflip-sparkle.gif" width="128" alt="Backflip + sparkle"><br>Backflip + sparkle</td><td align="center" valign="top" width="150"><img src="docs/animations/done-02-backflip-confetti.gif" width="128" alt="Backflip + confetti"><br>Backflip + confetti</td><td align="center" valign="top" width="150"><img src="docs/animations/done-03-jump-sparkle.gif" width="128" alt="Jump + sparkle"><br>Jump + sparkle</td><td align="center" valign="top" width="150"><img src="docs/animations/done-04-dance-note.gif" width="128" alt="Dance + note"><br>Dance + note</td><td align="center" valign="top" width="150"><img src="docs/animations/done-05-dance-headphones-note.gif" width="128" alt="Dance + headphones + note"><br>Dance + headphones + note</td></tr>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/done-06-jump-party-confetti.gif" width="128" alt="Jump + party + confetti"><br>Jump + party + confetti</td><td align="center" valign="top" width="150"><img src="docs/animations/done-07-spin-party-confetti.gif" width="128" alt="Spin + party + confetti"><br>Spin + party + confetti</td><td align="center" valign="top" width="150"><img src="docs/animations/done-08-proud-trophy-sparkle.gif" width="128" alt="Proud + trophy + sparkle"><br>Proud + trophy + sparkle</td><td align="center" valign="top" width="150"><img src="docs/animations/done-09-proud-trophy-crown.gif" width="128" alt="Proud + trophy + crown"><br>Proud + trophy + crown</td><td align="center" valign="top" width="150"><img src="docs/animations/done-10-rock-star.gif" width="128" alt="Rock star"><br>Rock star<br><sub>rare, 1 in 20</sub></td></tr>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/done-11-slam-dunk.gif" width="128" alt="Slam dunk"><br>Slam dunk<br><sub>rare, 1 in 20</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/done-12-disco.gif" width="128" alt="Disco"><br>Disco<br><sub>epic, 1 in 75</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/done-13-fireworks.gif" width="128" alt="Fireworks"><br>Fireworks<br><sub>epic, 1 in 75</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/done-14-solid-gold.gif" width="128" alt="Solid gold"><br>Solid gold<br><sub>legendary, 1 in 300</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/done-15-rainbow.gif" width="128" alt="Rainbow"><br>Rainbow<br><sub>legendary, 1 in 300</sub></td></tr>
</table>

### Waiting

Between your messages.

<table>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/waiting-01-breathe.gif" width="128" alt="Breathe"><br>Breathe</td><td align="center" valign="top" width="150"><img src="docs/animations/waiting-02-look.gif" width="128" alt="Look"><br>Look</td><td align="center" valign="top" width="150"><img src="docs/animations/waiting-03-stretch.gif" width="128" alt="Stretch"><br>Stretch</td><td align="center" valign="top" width="150"><img src="docs/animations/waiting-04-sip-coffee.gif" width="128" alt="Sip + coffee"><br>Sip + coffee</td><td align="center" valign="top" width="150"><img src="docs/animations/waiting-05-sway-headphones-note.gif" width="128" alt="Sway + headphones + note"><br>Sway + headphones + note</td></tr>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/waiting-06-nod-yoyo.gif" width="128" alt="Nod + yoyo"><br>Nod + yoyo</td><td align="center" valign="top" width="150"><img src="docs/animations/waiting-07-breathe-bubble.gif" width="128" alt="Breathe + bubble"><br>Breathe + bubble</td><td align="center" valign="top" width="150"><img src="docs/animations/waiting-08-gaze-seed.gif" width="128" alt="Gaze + seed"><br>Gaze + seed<br><sub>uncommon, 1 in 4</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/waiting-09-juggle-ball.gif" width="128" alt="Juggle + ball"><br>Juggle + ball<br><sub>uncommon, 1 in 4</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/waiting-10-balloon.gif" width="128" alt="Balloon"><br>Balloon<br><sub>uncommon, 1 in 4</sub></td></tr>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/waiting-11-campfire.gif" width="128" alt="Campfire"><br>Campfire<br><sub>rare, 1 in 20</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/waiting-12-beach-day.gif" width="128" alt="Beach day"><br>Beach day<br><sub>rare, 1 in 20</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/waiting-13-abducted.gif" width="128" alt="Abducted"><br>Abducted<br><sub>legendary, 1 in 300</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/waiting-14-pyjamas-the-goat.gif" width="128" alt="Pyjamas the GOAT"><br>Pyjamas the GOAT<br><sub>ultimate, 1 in 10,000</sub></td></tr>
</table>

### Asleep

After three quiet minutes, or when interrupted.

<table>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/asleep-01-sleep-zzz.gif" width="128" alt="Sleep + zzz"><br>Sleep + zzz</td><td align="center" valign="top" width="150"><img src="docs/animations/asleep-02-sleep-nightcap-zzz.gif" width="128" alt="Sleep + nightcap + zzz"><br>Sleep + nightcap + zzz</td><td align="center" valign="top" width="150"><img src="docs/animations/asleep-03-sleep-bubble-nightcap.gif" width="128" alt="Sleep + bubble + nightcap"><br>Sleep + bubble + nightcap</td><td align="center" valign="top" width="150"><img src="docs/animations/asleep-04-snow-day.gif" width="128" alt="Snow day"><br>Snow day<br><sub>rare, 1 in 20</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/asleep-05-ghost.gif" width="128" alt="Ghost"><br>Ghost<br><sub>rare, 1 in 20</sub></td></tr>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/asleep-06-vampire.gif" width="128" alt="Vampire"><br>Vampire<br><sub>epic, 1 in 75</sub></td></tr>
</table>

### Went wrong

The turn failed.

<table>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/went-wrong-01-sulk.gif" width="128" alt="Sulk"><br>Sulk</td><td align="center" valign="top" width="150"><img src="docs/animations/went-wrong-02-tremble-sweat.gif" width="128" alt="Tremble + sweat"><br>Tremble + sweat</td><td align="center" valign="top" width="150"><img src="docs/animations/went-wrong-03-sulk-cloud.gif" width="128" alt="Sulk + cloud"><br>Sulk + cloud</td><td align="center" valign="top" width="150"><img src="docs/animations/went-wrong-04-rainy-day.gif" width="128" alt="Rainy day"><br>Rainy day<br><sub>rare, 1 in 20</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/went-wrong-05-zombie.gif" width="128" alt="Zombie"><br>Zombie<br><sub>epic, 1 in 75</sub></td></tr>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/went-wrong-06-phoenix.gif" width="128" alt="Phoenix"><br>Phoenix<br><sub>mythic, 1 in 1,000</sub></td><td align="center" valign="top" width="150"><img src="docs/animations/went-wrong-07-blue-screen.gif" width="128" alt="Blue screen"><br>Blue screen<br><sub>secret, 1 in 3,000</sub></td></tr>
</table>

### When you touch it

Tap the mascot on the Touch Bar.

<table>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/when-you-touch-it-01-hearts.gif" width="128" alt="Hearts"><br>Hearts</td><td align="center" valign="top" width="150"><img src="docs/animations/when-you-touch-it-02-ticklish.gif" width="128" alt="Ticklish"><br>Ticklish</td><td align="center" valign="top" width="150"><img src="docs/animations/when-you-touch-it-03-high-five.gif" width="128" alt="High five"><br>High five</td><td align="center" valign="top" width="150"><img src="docs/animations/when-you-touch-it-04-startled.gif" width="128" alt="Startled"><br>Startled</td><td align="center" valign="top" width="150"><img src="docs/animations/when-you-touch-it-05-peekaboo.gif" width="128" alt="Peekaboo"><br>Peekaboo</td></tr>
<tr><td align="center" valign="top" width="150"><img src="docs/animations/when-you-touch-it-06-blushing.gif" width="128" alt="Blushing"><br>Blushing</td><td align="center" valign="top" width="150"><img src="docs/animations/when-you-touch-it-07-dizzy.gif" width="128" alt="Dizzy"><br>Dizzy</td><td align="center" valign="top" width="150"><img src="docs/animations/when-you-touch-it-08-woken-up.gif" width="128" alt="Woken up"><br>Woken up</td><td align="center" valign="top" width="150"><img src="docs/animations/when-you-touch-it-09-answer-me.gif" width="128" alt="Answer me"><br>Answer me</td></tr>
</table>

### Codex

Codex plays the same scenes with its own robot.

<table>
<tr><td align="center"><img src="docs/animations/codex-thinking.gif" width="128" alt="Codex, thinking"><br>Thinking</td><td align="center"><img src="docs/animations/codex-running-a-command.gif" width="128" alt="Codex, running a command"><br>Running a command</td><td align="center"><img src="docs/animations/codex-editing.gif" width="128" alt="Codex, editing"><br>Editing</td><td align="center"><img src="docs/animations/codex-done.gif" width="128" alt="Codex, done"><br>Done</td></tr>
</table>

<!-- /animations -->

## Credits

The mascot is Anthropic's Claude Code character, and this is not an official Anthropic or OpenAI project. Ask before
using the mascot in something you publish.
