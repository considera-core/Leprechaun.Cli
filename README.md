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
