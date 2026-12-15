# LazyPolyRepoExpress / LePREchaun

<img src="leprechaun.png" width="128" alt="Crazy dumb AI leprechaun boi">

A command-line framework for managing multiple related repositories (poly-repo) with ease.

## Getting Started

## 0. EZ Quickstart
Powershell: 
```powershell
mkdir \Environments\Considera\Dev\Leprechaun
cd \Environments\Considera\Dev\Leprechaun
git clone https://github.com/considera-core/Leprechaun.Cli.git
cd .\Leprechaun.Cli
& .\Dispatch\Leprechaun-Install.ps1
leprechaun version
leprechaun integrity
```

## 1. Hosting

### Cloning the LePREchaun CLI

```bash
gh repo clone considera-core/Leprechaun.Cli
```

Alternatively, you can use Git to clone the repository:

```bash
git clone https://github.com/considera-core/Leprechaun.Cli.git
```

### Forking the LePREchaun CLI

**For public usage:**
- Fork the repository

**For private usage:**
- First, visit https://github.com/new/import
- Then, set the URL to https://github.com/considera-core/Leprechaun.Cli.git
- Set your new repositories details and "Begin Import"
- Clone on your local machine
- Cmd and cd to your repo
- Add upstream remote to sync with the root repository: git remote add upstream https://github.com/considera-core/Leprechaun.Cli.git
- Verify: git remote -v
- Fetch: git fetch upstream
- Any changes in the upstream master are highly recommended to be merged into your origin master.

## 2. Installation

Installing will run the build command and add `C:\.leprechaun\Leprechaun.Cli\bin` to your user PATH. Everything generated lives under `C:\.leprechaun\Leprechaun.Cli`: the command shortcuts in `bin`, the cache index in `cache`, and backups of your PATH. No symbolic links or administrator rights are needed.

```powershell
& .\Dispatch\Leprechaun-Install.ps1
```
```bat
& .\Dispatch\Leprechaun-Install.bat
```

## 3. Refresh Environment if Needed

See the documentation for your shell on how to refresh the environment variables. I use `refreshenv` in PowerShell.

## 4. Building

The `build` command will generate all of your command aliases under `C:\.leprechaun\Leprechaun.Cli\bin`. This should be in your User PATH.

```powershell
leprechaun build
```

Or directly:
```powershell
& .\Dispatch\Leprechaun-Build.ps1
```
```bat
& .\Dispatch\Leprechaun-Build.bat
```

## 5. Editing

The `edit` command will open this repository in VS Code.

```powershell
leprechaun edit
```

Or directly:
```powershell
& .\Dispatch\Leprechaun-Edit.ps1
```
```bat
& .\Dispatch\Leprechaun-Edit.bat
```

## 6. Indexing

The `index` command will generate the cache index for the repository.

Every value in the CSVs under `.\Data` becomes a leaf file under `C:\.leprechaun\Leprechaun.Cli\cache`: the cache key `Name[a][b]` is stored in `cache\Name\a\b.value`, so a lookup is one file read (O(1)) no matter how much data there is. The index is rebuilt from scratch each time, so rerun it after editing anything under `.\Data`. Without an index, commands still work from the CSVs but warn that an index is necessary.

```powershell
leprechaun index
```

Or directly:
```powershell
& .\Dispatch\Leprechaun-Index.ps1
```
```bat
& .\Dispatch\Leprechaun-Index.bat
```

## 7. Cleaning

The `clean` command will remove the generated cache and build artifacts.

```powershell
leprechaun clean
```

Or directly:
```powershell
& .\Dispatch\Leprechaun-Clean.ps1
```
```bat
& .\Dispatch\Leprechaun-Clean.bat
```

## 8. Listing

The `list` command prints the data under `.\Data` for reference. It reads the CSVs directly, so it needs no index.

```powershell
leprechaun list orgs                      # o, org, orgs
leprechaun list suites [<OrgId>]          # s, suite
leprechaun list projects [<OrgId> [<SuiteId>]]                # p, proj, projs
leprechaun list modules [<OrgId> [<SuiteId> [<ProjectId>]]]   # m, mod, mods
```

Without an organization, `modules` lists every module with its actions. With one, it lists the modules each project enables.

## 9. Versions

The `version` command prints the release version of Leprechaun.Bff, Leprechaun.Cli, Leprechaun.Gui and Leprechaun.Proxy. For each one it shows the local version, the latest version on origin, whether it is available or has an update, and whether it is running (apps) or built (CLI). `--offline` skips the network.

Versions are git tags created by the `CI | Publish` workflow (`.github/workflows/publish.yaml`, `release/release.cjs`), the same versioning as Leprechaun.Gui. A push to master releases `1.2.3`, and a push to any other branch tags a `1.2.3-N.BRANCH` prerelease, which `CI | Cleanup` deletes when the branch's PR closes. A commit header starting with `Major` or `Minor` bumps that part of the version; any other header is a patch: `[Major|Minor] [ZC-CORE-123] Title`.

```powershell
leprechaun version
```

## 10. Tools

The `tools` command installs the recommended tools that are missing for your terminal: Code, Choco, OpenSSL, Npm, Ng, Dotnet and Java. Ng is installed through npm and the rest through winget. Only PowerShell is supported for now.

```powershell
leprechaun tools powershell
leprechaun tools powershell --exclude Java Choco     # everything but these
leprechaun tools powershell --include Npm,Ng         # only these
leprechaun tools powershell --dry-run
```

## 11. Integrity

The `integrity` command checks the Leprechaun repos (Bff, Gui, Proxy) and every Leprechaun instance on this machine, found the same way as [`instances`](#12-instances). For each one it checks that it is where it belongs, whether it is clean or dirty, and whether it is behind its upstream (after a fetch). The base and the apps are grouped in the Leprechaun suite folder `<drive>:\Environments\Considera\Dev\Leprechaun`, whichever instance you run from. Forks can live anywhere you like:

- Bff, Gui and Proxy: `Leprechaun\<Repo>`, e.g. `C:\Environments\Considera\Dev\Leprechaun\Leprechaun.Bff`. A fork uses these same copies, never its own.
- The base instance: `Leprechaun\Leprechaun.Cli`. It shows as Missing when there is no base instance anywhere.
- A fork: wherever the `RootRepoPath` of its own `Config\Lazy.config` says, e.g. `C:\Environments\Tyler\Dev\Vanguard\eagle-vanguard-leprechaun-cli`. A fork without one counts as in place wherever it is. To move a fork, either move it and update `RootRepoPath`, or update `RootRepoPath` and let `--fix` move it.

It also warns when the `lpre` row in `Data\Organizations.csv` doesn't point at `/Environments/Considera/Dev`, because `leprechaun gui` and `FnAppLaunch` find Bff, Gui and Proxy through that row. Keep it unchanged in a fork.

```powershell
leprechaun integrity
leprechaun integrity --fix             # move misplaced repos and instances into place, clone missing ones
leprechaun integrity --update          # pull incoming changes (asks first when one is dirty)
leprechaun integrity --root D:\Src     # also search this folder for instances
```

The running instance can't move itself, and moving the active instance would break the bin forwarders while they are in use. So `--fix` asks before moving either one, then moves it in a new window after the command exits. When the active instance moves, that window also rebuilds the bin forwarders.

## 12. Instances

The `instances` command looks for every Leprechaun instance on this machine: Leprechaun.Cli clones and forks, whatever their folder is called. It prints each one as its own block with these fields:

- `Identifier` is `Base.Leprechaun.Cli`, or `<Nickname>.Leprechaun.Cli` for a fork. The nickname is the repo name without `Leprechaun.Cli` (or `leprechaun-cli`), `LazyPolyRepoExpress` or `lpre`, so `Vanguard-LazyPolyRepoExpress` becomes `Vanguard.Leprechaun.Cli`.
- `Type` is `BASE` for a clone of considera-core/Leprechaun.Cli and `FORK` for anything else.
- `Active` is `YES` for the instance the bin forwarders in `C:\.leprechaun\Leprechaun.Cli\bin` route to, and `NO` otherwise.
- Then its origin, branch, version and integrity status, and its number of organizations, suites and projects.

Only `instances` and `integrity` search for instances. Every other command runs from the active instance.

```powershell
leprechaun instances [<Op>] [--detailed] [--root <Path>] [--offline]

leprechaun instances                 # view (the default op): every instance
leprechaun instances --detailed      # also counts internal and external modules and commands
leprechaun instances active          # only the active instance, without searching (add --detailed for its details)
leprechaun instances pick            # reinstall from an instance (asks which), making it the active one
leprechaun instances pick 2          # or by number, path or identifier (Base.Leprechaun.Cli, or just Base)
leprechaun instances --root D:\Src   # also search this folder
leprechaun instances view --offline  # do not fetch before checking for incoming changes
```

### Upgrading a fork from base

The `upgrade [<N|P|I>]` op brings a fork up to date with the base. There is only one base, considera-core/Leprechaun.Cli `master`, so you never pick it.

```powershell
leprechaun instances upgrade             # the active instance, if it is a fork that is out of sync
leprechaun instances upgrade 2           # or a fork by number, path or identifier (Vanguard.Leprechaun.Cli, or just Vanguard)
```

With no argument it checks the active instance. If that instance is a fork and its checked out branch is missing commits from the base, it gets upgraded. If it is the base, or it is already in sync, the command says so and changes nothing.

The upgrade adds an `upstream` remote pointing at the base if there isn't one, fetches it, and merges `upstream/master` into the fork's **checked out branch without committing**. The base's changes are left as uncommitted changes for you to review: `git commit` keeps them (and records the merge), and `git merge --abort` drops them. Conflicts are left in place for you to resolve before committing. Nothing is pushed.

The fork must have no uncommitted changes first, so your own work doesn't get mixed into the upgrade. When the fork being upgraded is the instance running the command (the usual case), the merge runs in a new window after the command exits, because it rewrites the batch files the command is running through.
