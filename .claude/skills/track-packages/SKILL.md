---
name: track-packages
description: Find installed pacman, AUR and flatpak packages that are missing from the package lists in dot_packages, add the ones that are clearly used and ask about the rest. Use when asked to clean up, track, sync or check installed packages, or after installing something that should be on the lists.
---

# Track packages

`dot_packages/` lists what a new machine should get. Goal: every explicitly
installed package is either on a list or a deliberate leftover.

| Source  | List                                                        |
|---------|-------------------------------------------------------------|
| pacman  | `00-system_packages`: base system, CLI and development tools |
|         | `10-hyprland`: the desktop session                          |
|         | `20-applications`: programs the user opens                  |
|         | `30-nvim`: Neovim and what its plugins need                 |
| yay     | `yay_packages`                                              |
| flatpak | `flatpak_packages`                                          |

One name per line, no comments: `install_packages.sh` passes every line to the
installer. It picks up any `NN-name` file, so suggest a new list only when a
group of packages fits none of these.

## 1. Gather

```sh
dot_packages/executable_check-untracked-packages.sh
```

It reads the lists next to it, so run this copy and not the one in
`~/.packages`. It is read-only and needs no sudo. "yay" there means foreign: not in the pacman
repositories. Such a package may have been built locally, so check that it
exists with `yay -Si <name>` before listing it.

## 2. Judge use

Sort every untracked package into **used** or **unsure**. No single column
settles it:

- `history` counts shell history lines that run one of its commands. A few
  recent runs are good evidence. Zero means nothing for GUI apps, libraries and
  daemons, and a common command name can belong to something else.
- `last-read` is when a command's file was last read. Updates, backups and
  scans also change it, so a date equal to `updated` is no evidence.
- `updated` is the last install or upgrade. `/var/log/pacman.log` has the first
  install, and what was installed along with it.
- `enabled-units` lists its services that start by themselves: strong evidence.
  Services set up by the program itself are missing, so also look through
  `systemctl list-units --type=service`.
- `required-by` means something else needs it. If only that is true, it belongs
  to the other package and need not be listed.

Then look for what the table cannot show: a config directory with recent
changes, a key binding or script in this repo that calls it, a project in
`~/Development` or `~/Projects` that needs it. Only report counts and dates from
shell history; it can contain secrets, so never print its lines.

**Used** needs evidence you can state in a few words. Otherwise it is unsure.

## 3. Add the used ones

Edit the lists in this repo, never `~/.packages`: that copy is overwritten by
`chezmoi apply`. Add each package to the list for its source, next to related
ones, and leave existing lines alone.

## 4. Ask about the rest

Use AskUserQuestion, with related packages grouped in one question (all of
TeX Live, all JDKs). Say what each package is, its size and what you found.
Offer:

- **Track:** add it to its list.
- **Remove:** collect it for the command in step 5.
- **Leave:** keep it installed and unlisted. It comes up again next time.

Also ask about anything under "Tracked but not installed" (drop the line or
install it) and "In the wrong list" (move it).

## 5. Finish

1. Run the script again. Only packages the user chose to leave or remove may
   remain.
2. Show `git diff dot_packages`, then run `chezmoi diff ~/.packages` and
   `chezmoi apply ~/.packages`. Stop if the diff shows changes that are not
   yours.
3. Never remove packages yourself. Give the user one command per source to
   run: `sudo pacman -Rns <names>` (also for AUR packages) or
   `flatpak uninstall <ids>`. For pacman, first run `pacman -Rsp <names>`,
   which only prints, and point out any extra package it would take along that
   the user might miss.
4. Commit only when asked, with a subject like `packages: track <what>`.
