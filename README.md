# capsule

**Lets a command loose on a folder without any risk to the folder.** What it changes is kept aside until you have had a look: then you take it over, or throw it away.

## What it is for

An install script, a language model, a tool that you found on the internet: sometimes you want to run something without quite trusting it. In a capsule it sees your project and can do as it likes
there, but the real files stay as they are. It sees nothing else of your computer, and gets to no website that you have not named.

- **Look before you keep.** See what has changed, have your tests run on it, and only then let it through.
- **Many at once.** Ten of them can work on the same project without getting in each other's way.
- **Quick.** After the first time another one opens in about 20 ms, even for thousands of files.
- **Nothing to set up.** No Docker, no images, nothing running in the background, and it does not care about git.

Use it for coding agents, for tests, and for trying things. It keeps mistakes and nosy programs out of your files. **It is not made for somebody who sets out to attack you**: for that put a virtual machine around it.

It works with the ordinary Blood, 0.0.30, and on Linux only.

## Getting started

For Linux on x86-64, with Clang, and [bubblewrap](https://github.com/containers/bubblewrap) 0.11 or later. It works with the ordinary [Blood](https://blood-lang.org) 0.0.30.

```sh
git clone https://github.com/Maplesoup/blood-capsule && cd blood-capsule
sh setup.sh                    # fetches the compiler and what else it is built with into this folder
export PATH="$PWD/bin:$PATH"
blood test pkg/capsule
```

These try it for real, as whole programs:

```sh
sh apps/capsule/check.sh
```

Your own program goes into a folder under `apps`. It is listed in `workspace.blood`, and has `Dep { name: "capsule", .. }` in its `package.blood`.

## Using it

    capsule open . try-1 --read ~/.cargo --cache ~/.npm --site registry.npmjs.org
    capsule run try-1 'npm install && npm test'
    capsule changes try-1 --diff
    capsule apply try-1 --check 'npm test'       # or: capsule discard try-1

It knows nothing of git, and works on any folder. In a git repository what is applied are changes like your own, and you commit them as ever.

Linux only. It takes [bubblewrap](https://github.com/containers/bubblewrap) 0.11 or later (`bwrap --version`). Build the command with
`blood build capsuleapp.main --release -o capsule`. In a program it is `capsule.open`, `run`, `changes`, `apply`, `fork` and `discard`: see the top of
`capsule.blood`.

## What a command may do

| | |
|---|---|
| its folder | read and write; what it writes only the sandbox sees |
| `/usr`, `/opt` and what programs need of `/etc` | read |
| `/tmp`, the home folder | its own, and empty at first. They last as long as the sandbox |
| anything else | not there. `--read PATH` shows more |
| `--cache FOLDER` | read as it is outside; what is written stays in the sandbox. Do not let others write there meanwhile |
| `--write FOLDER` | changes it for real, at once and without a check: only for what it is to hand on |
| network | none. `--site HOST` allows one, on ports 80 and 443, for programs that heed `https_proxy`, as most do. `--site localhost:5432` is this machine, for all programs |
| time | half an hour for a command, `--seconds N` |
| `--memory MB`, `--processes N` | for a command with all it starts. Refused where the machine can not hold it to that |
| `--space MB` | what the sandbox may write in all. It is looked at a few times a second, so a fast writer gets somewhat further before it is stopped |

When it stops something, it says so, and what would allow it.

## Applying

- `--check COMMAND` runs on what the folder will be: the changes, with all that you have changed meanwhile. Only if it goes well is anything written.
- The check sees what is applied, and not what is left out. If the tests need packages that were added, install them in the check: `--check 'npm ci && npm test'`.
- Without a check the folder has to be as it was when the sandbox was opened. Files that `.gitignore` names do not count.
- What was changed on both sides is never written over. Nothing is applied then, and it says which files.
- Left out: what `.gitignore` names (`--also PATH` brings it), links that lead out of the folder, and all of `.git`: git runs what is in there, so a command
  could have something run outside.
- If it was cut short, apply again.

Look at the changes before you run them. What was applied is code like any other, and whoever wrote it could change the tests, too.

## What it costs

The first sandbox on a folder copies it once. After that, on a project with 7,800 files and 255 MB: 20 ms to open another, 70 ms if a file has changed, 10 ms for
a command to start, and as much disk as is changed. All in `~/.local/share/capsule`, or `CAPSULE_HOME`, which has to be a disk of this machine.
`discard` frees what nobody needs any more.

`open .. --in-memory` keeps what is changed in memory (`/dev/shm`), while the copy of the folder stays on disk. It helps where many small files are written and
synced, as in installs and databases, and hardly for compilers. Everything counts against the memory of the machine, so give it `--space`, too. It is gone when
the machine starts anew.

## On another machine

In a program, `state_of` says exactly what is in a sandbox, as a list of files with what their content hashes to. Another machine asks `lacking` which contents it does
not have, keeps them with `keep_blob`, and has the same with `open_items`. All but `.git` is in it, what is ignored as well. How the contents get there is up to you:
[agents](https://github.com/Maplesoup/blood-cortex) sends them between its nodes.

## What it is not

- **It guards against mistakes and nosy programs, not against somebody who knows how to break out of the kernel.** For code from strangers put a virtual machine
  around it. `Jail` in `jail.blood` is where another way would be plugged in.
- Whoever may reach a site may tell it anything that it can read. Variables of `--env` are written down with the sandbox.
- A program can not rename a folder that was there before its command began, or before a fork (`EXDEV`, as in Docker). `mv` and most tools copy then.
- No Docker inside, and no sandbox in a sandbox. So a browser has to be started with its own sandbox turned off.
- A sandbox can be forked 24 times in a row with changes in between.

`sh apps/capsule/check.sh` tries all of this for real.
