<div align="center">

# tether

### Your files, tied to an external backup

**tether** is a small **shell CLI** that backs up the folders you choose to an
external drive with **rsync**. It shows you what will change first, and keeps
deleted and replaced files in a trash folder.

![Bash Script](https://img.shields.io/badge/bash_script-%23121011.svg?style=for-the-badge&logo=gnu-bash&logoColor=white)

<code>tether sync</code>

</div>

## Background

I back up the personal files on my Linux laptop to an external SSD. If the
laptop breaks, or I move to a new one, I want to copy everything back and carry
on without working out what's missing.

### The problem

I used to copy files by hand, and the laptop and the SSD drifted apart:

* **Files lived in only one place.** Many of my pictures were only on the SSD,
  and some files on the laptop had never been copied to it.
* **The folders have different names.** `~/Pictures` is `media/` on the drive,
  so each copy meant remembering what goes where, and it was easy to miss one.
* **I couldn't tell if a copy had finished.** One that stopped halfway looks
  complete until you compare both sides, which I had to do by hand.
* **Deleted files had no safe option.** A plain copy leaves them on the drive
  forever. A mirror removes them for good, and would also have wiped the
  pictures that were only on the SSD.

### The tool

**tether** makes each folder on the drive match the one on your computer:

* **Look first.** `tether diff` shows what would change, without changing anything.
* **Check everything before copying.** One missing or empty folder stops the
  whole run, so a mistake can't empty a backup.
* **Keep what gets removed.** Deleted and replaced files move to a trash folder
  on the drive.
* **Know the drive.** tether only writes to a drive you marked, and refuses a
  different drive mounted at the same path.

## Installation

You need Linux, `bash` 4.4 or newer, and `rsync`.

```bash
# Clone it anywhere you like
git clone https://github.com/ditramadia/tether.git
cd tether

# Put it on your PATH
mkdir -p ~/.local/bin
ln -s "$(pwd)/tether.sh" ~/.local/bin/tether
```

Make sure `~/.local/bin` is on your `PATH`, then check that it works:

```bash
tether help
```

**The drive** needs a Linux filesystem such as ext4. exFAT and FAT32 can't store
Linux permissions, owners and symlinks. To see what yours uses:

```bash
findmnt -no FSTYPE --target /media/you/my-ssd
```

## Your first backup

**1. Choose the folders.** Run this inside the cloned folder, then edit the new file:

```bash
mkdir -p ~/.config/tether
cp map.conf.example ~/.config/tether/map.conf
```

Each line is `folder in your home|name on the drive`:

```
Documents|documents
Work/notes|notes
```

**2. Mark the drive and choose it.** `my-ssd` is the name tether will know it by.

```bash
tether mark /media/you/my-ssd my-ssd
tether switch my-ssd
```

**3. Look, then copy.**

> If the drive already has a folder with one of these names, check the `diff` for
`*deleting` lines. Those files are only on the drive, and `sync` would move them
to the trash. To keep them in the backup, copy them to your computer first.

```bash
tether diff
tether sync
```

**4. Check.** This should now say `No differences`:

```bash
tether diff
```

## Commands

| Command | What it does |
| --- | --- |
| `tether mark <path> [name]` | Marks a folder, usually a drive, as a backup target. The name defaults to the folder's name. |
| `tether switch [name]` | Chooses the target to use. Without a name, lists all targets, with `*` beside the current one. |
| `tether diff` | Shows what `sync` would change, without changing anything. |
| `tether sync` | Makes the target match your folders. |

### Reading the output

`diff` and `sync` print one line for each change:

| Line | Meaning |
| --- | --- |
| `>f+++++++++ notes.txt` | New file |
| `>f.st...... notes.txt` | Changed file: its size (`s`) and time (`t`) differ |
| `*deleting   notes.txt` | No longer on your computer, so `sync` moves it to the trash |
| `cd+++++++++ photos/` | New folder |
| `.d..t...... photos/` | Only the folder's time differs, which is harmless |

### Exit codes

| Code | Meaning |
| --- | --- |
| `0` | Synced, or no differences |
| `1` | `diff` found differences |
| `2` | Refused, or an error |

## Restoring files

The backup is made of normal files and folders, so you don't need tether to restore them.

> **Lost files on your computer? Restore them before you run `sync`.** tether
> would treat them as deleted and move their copies to the trash. They would
> still be there, but harder to find.

Copy one file back:

```bash
cp -a /media/you/my-ssd/documents/notes.txt ~/Documents/
```

Copy a whole folder back. This overwrites files with the same name:

```bash
cp -a /media/you/my-ssd/documents/. ~/Documents/
```

Deleted and older versions are in the trash. It appears the first time a sync removes or replaces something, and holds one folder for each of those syncs:

```bash
ls /media/you/my-ssd/.tether/trash
find /media/you/my-ssd/.tether/trash -name 'notes.txt'
```

The trash isn't cleaned up automatically. To free space, delete old folders inside `.tether/trash` by hand.

## Configuration

| File | Contents |
| --- | --- |
| `~/.config/tether/map.conf` | The folders to back up, which you edit |
| `~/.config/tether/targets.conf` | Known targets, written by `tether mark` |
| `~/.config/tether/current` | The current target, written by `tether switch` |

In `map.conf`, empty lines and lines starting with `#` are ignored. Removing a line stops backing up that folder, and leaves its copy on the drive alone.

To use another marked target for one command, set `TETHER_TARGET`:

```bash
TETHER_TARGET=/media/you/other-ssd tether diff
```

On the drive, tether only touches the folders named in `map.conf` and its own `.tether` folder:

```
my-ssd/
├── .tether/
│   ├── name         # The drive's name
│   ├── last_sync    # When the last successful sync ended
│   └── trash/       # Deleted and replaced files, by date and time
└── documents/       # Your backed-up folders
```

## Good to know

* **Empty folders are refused.** An empty source usually means something went wrong. Comment out the line in `map.conf` until the folder has files in it.
* **Nothing is skipped.** There is no exclude list yet, so generated folders such as `node_modules` are copied too.
* **It's a copy, not a history.** The trash keeps old versions, but use a real versioned backup tool if you need to go back to any date.

## Design decisions

* **rsync does the copying.** It is fast, well tested, and only copies what changed. tether adds the checks around it.
* **A list of folders, not the whole home folder.** Home is full of caches and settings. Naming each folder keeps the backup small and makes it clear what is in it.
* **The name is stored on the drive.** Two drives can be mounted at the same path at different times, so a path alone doesn't say which drive it is.
* **Validate before acting.** Every folder is checked before the first one is copied, so a problem in the last folder can't leave the backup half done.
* **One script per command.** `tether.sh` only routes commands to `tether.d/*.sh`. Shared code is in `tether.d/lib.sh`.

## Tests

```bash
bash test/run.sh
```

The tests use temporary folders and never touch your files or your drive.

## License

MIT — See [LICENSE](LICENSE) for the full text.
