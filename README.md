## Getting Started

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
- Then, set the URL to https://github.com/considera-core/LazyPolyRepoExpress.git
- Set your new repositories details and "Begin Import"
- Clone on your local machine
- Cmd and cd to your repo
- Add upstream remote to sync with the root repository: git remote add upstream https://github.com/considera-core/LazyPolyRepoExpress.git
- Verify: git remote -v
- Fetch: git fetch upstream
- Any changes in the upstream master are highly recommended to be merged into your origin master.

## 2. Installation

Installing will set up the necessary environment variables, add the `.\Bin` and `.\Dispatch` directories to your PATH, and run the build command.

```powershell
& .\Dispatch\Leprechaun-Install.ps1
```
```bat
& .\Dispatch\Leprechaun-Install.bat
```

## 3. Refresh Environment if Needed

See the documentation for your shell on how to refresh the environment variables. I use `refreshenv` in PowerShell.

## 4. Building

The `build` command will generate all of your command aliases under the `.\Bin` directory. This should be in your User PATH.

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