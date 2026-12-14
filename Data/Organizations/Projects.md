# Projects

An individual codebase that can be run and tested. Projects are grouped into suites, which are grouped into organizations.

## Schema

`ProjectIdentifier: string`: The command option and identifier for the project.

`ProjectFriendlyIdentifier: string`: The friendly identifier of the project. File and directory names will use this.

`ProjectFrameworkIdentifier: string`: The framework identifier for the project. This is used to determine which framework command to use when running the project.

`ProjectFriendlyName: string`: The friendly name of the project.

`ProjectType: string`: The type of project. This is used to determine which framework command to use when running the project.
- `Client`, `Server`, `Lambda`, `Unity` or `Misc`: one framework in one directory.
- `Fullstack`: a server and its Angular client in one repository (ex: an ASP.NET BFF with a `client` folder). The
  framework column names the server framework. `app launch` starts both (`--server` or `--client` for one), the npm,
  npx and ng commands and WebStorm use the client root, and git, Rider and NuGet use the project root.

`ProjectDescription: string`: A brief description of the project.
- Optional (use `NULL`)

`ProjectRootPath: string`: The root path of the project's codebase.

`IsExternal: boolean`: Whether the project is external to Leprechaun. They will be treated as a separate module with their own set of commands.

`AwsProfile: string`: The AWS profile `aws profile` switches to for this project (ex: `consideraweb-prod`).
- Optional (use `NULL`): `NULL` or blank uses the project identifier
- Empty fields read as `NULL`

`NgLaunchScript: string`: The npm script `app launch` runs for an Angular project or a Fullstack client (ex: `start`).
- Optional (use `NULL`): `NULL` or blank runs `root-run`

`NgInstallScript: string`, `NgTestScript: string`: The npm scripts for installing and testing the Angular app.
- Optional (use `NULL`)

`ProjectServerRootPath: string`: The server root, relative to the project root (ex: `my-app` for `my-app/my-app.csproj`).
The server framework runs here.
- Optional (use `NULL`): `NULL` or blank uses the project root

`ProjectClientRootPath: string`: The Angular client root, relative to the project root (ex: `my-app/client`).
- Optional (use `NULL`): `NULL` or blank uses the project root

`ProjectDotEnvPath: string`: The `.env` file `app launch` loads into the server's environment, relative to the project
root or absolute (ex: `my-app/.env`). Lines are `KEY=VALUE`; blank lines and `#` comments are skipped, and one pair of
surrounding quotes is removed from a value. Pass `--no-env` to launch without it.
- Optional (use `NULL`): `NULL` or blank searches for the first `.env` in the server root, then the project root, then
  the folders one and two levels below the project root (skipping `node_modules`, `bin`, `obj` and dot folders)
