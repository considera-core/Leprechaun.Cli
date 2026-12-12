# Favorites

Function runs pinned to the top of Leprechaun.Gui's Modules list. Each row is one run, the same as typing it at the
organization or suite entry, e.g. `consideraweb app launch beta --deps`. Only the GUI reads this file; the CLI does not.
The GUI saves the whole file when a favorite is added or removed.

## Schema

`FavoriteOrganizationIdentifier: string`: The organization's command identifier (`OrganizationCommandIdentifier`).

`FavoriteSuiteIdentifier: string`: The suite's command identifier (`SuiteCommandIdentifier`).
- Optional (use `NULL`): without one, the run fans out over every active suite.

`FavoriteModule: string`: The function's module (`FunctionModule` in Functions.csv).

`FavoriteAction: string`: The function's action (`FunctionAction` in Functions.csv).

`FavoriteProjectIdentifier: string`: The project's identifier (`ProjectIdentifier`). Needs a suite.
- Optional (use `NULL`): without one, the run fans out over the suite's projects.

`FavoriteArgs: string`: Arguments and flags, e.g. `--deps` or `--fix`. `--here` runs inside the BFF and captures the
output; without it the function opens its own terminal tab. No commas, since the readers split on them.
- Optional (use `NULL`)
