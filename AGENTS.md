# Working on tend-examples

An example is one directory that somebody else can run: three commands make
it, one script proves it, one command ends it. Read `wireguard-mesh/` before
you write another: it is the pattern.

## What an example has

- `README.md`, for a reader who knows neither the example nor this repository:
  what it sets up, the commands, how long they take, and the things to know
  (what a change looks like, what is not covered). About 60 lines.
- `*.tf`: the machines, with the tag `tend-ex-<directory>` (the mesh keeps
  `tend-mesh`). Terraform also makes the secrets, and writes one JSON file
  with what tend needs of the machines.
- `fleet.hcl`, written by hand: it reads that JSON file and says what runs
  where.
- `tend/<group>/`: one config directory per group.
- `verify`: checks from outside that the setup works and that nothing is
  reachable that should not be. It prints one line per check, ends with
  "N ok, M failed", and fails if anything did.
- `.gitignore` for the files that Terraform generates.
- Where the example keeps backups: a `restore-drill` that restores the latest
  one to a new machine, checks something that was written before, and removes
  the machine. It has a Terraform state of its own.

## Rules

- Nothing secret and nothing of one machine in git: no keys, tokens, state,
  addresses, absolute paths or user names. Secrets go to `secrets/` (0600,
  ignored), and a config reads them with `sensitive(file(...))`.
- A list in one file decides how many machines there are. Adding and removing
  one is an edit of that list and the same three commands.
- Pin what you install: a package by its repository and version where the
  example depends on it, a download by version and checksum.
- Use tend's types. An `exec` is for what no type does, with a comment that
  says so.
- Commands in a README use `tend` from the `PATH`.
- Commit only the directory of your example:
  `git add <directory> && git commit -m "..." -- <directory>`. Other people
  work in the other directories at the same time. The files at the top are
  changed by one person; say what they should gain.
