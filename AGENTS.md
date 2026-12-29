# Working on tend-examples

An example is one directory that somebody else can run: three commands make
it, one script proves it, one command ends it. Read `wireguard-mesh/` before
you write another: it is the pattern.

## What an example has

The top of an example shows what belongs to whom, and nothing else:

```text
README.md       what it sets up, the commands, the things to know
fleet.hcl       tend: which hosts there are and what runs where, written by hand
tend/           tend: a config directory per group that has something of its own,
                and modules/ for what several of them share
terraform/      Terraform: the machines, the secrets, and the list of machines
verify          checks the result from outside
restore-drill   only where the example keeps backups
```

- `terraform/` holds every `.tf` file, its templates, the lock file and the
  list (`*.auto.tfvars`). Terraform is run from the example's directory:
  `terraform -chdir=terraform apply`. Its state stays in `terraform/`.
- The machines carry the tag `tend-ex-<directory>` (the mesh keeps
  `tend-mesh`). Terraform also makes the secrets, and writes one JSON file
  with what tend needs of the machines.
- What Terraform generates for tend and ssh lies at the top of the example
  and is ignored by git: that JSON file, `ssh_config`, `known_hosts` and
  `secrets/`. `fleet.hcl` reads the JSON file and nothing else of Terraform.
- `README.md` is for a reader who knows neither the example nor this
  repository. It starts with what the example sets up and a few lines on
  what is where, then the commands and how long they take, then the things
  to know (what a change looks like, what is not covered). About 60 lines.
- `verify` prints one line per check, ends with "N ok, M failed", and fails
  if anything did. It also checks that nothing is reachable that should not
  be.
- Where the example keeps backups: a `restore-drill` that restores the latest
  one to a new machine, checks something that was written before, and removes
  the machine. Its Terraform has a state of its own, in `terraform/drill/`,
  so a drill never touches the state of the real machines. What it generates
  lies at the top with `drill` in its name and is gone when the drill is.
  tend gets the drill's machine in one of two ways: a `hosts` block in
  `fleet.hcl` that is empty while there is no drill (`nextcloud/`), or a
  fleet file of the drill's own in `tend/` (`postgres-replica/`).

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
