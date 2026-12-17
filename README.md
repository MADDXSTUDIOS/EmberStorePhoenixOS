# Ember Store

The app list for **Ember Store**, the app store built into [Phoenix OS](https://github.com/MADDXSTUDIOS/Phoenix-OS) for CC: Tweaked.

Every Phoenix OS computer reads [`apps.cfg`](apps.cfg) from this repo when the store opens. Add an app here and it shows up in the store straight away; no Phoenix OS update needed.

## Adding an app

Add an entry to `apps.cfg`:

```lua
{
    id = "my-app",                 -- folder it installs to (/opt/my-app): letters, numbers, dashes
    name = "My App",
    author = "Your name",
    category = "Tools",            -- Music, Games, Tools, Network...
    summary = "One line about it",
    description = "A paragraph shown on the app's page.",
    version = "1.0.0",             -- or versionUrl: a file whose first line is the version
    files = {                      -- main.lua is what runs; add more files if it needs them
        ["main.lua"] = "https://raw.githubusercontent.com/you/my-app/main/myapp.lua",
    },
    w = 46, h = 15,                -- window size (or maximised = true)
    needs = "A speaker",           -- optional: shown on the app's page
    eula = "phoenix",              -- optional: a licence to agree to first ("phoenix" = the
                                   -- Phoenix Software licence, a link to a text file, or the text)
    badge = "verified",            -- optional, set by Phoenix Software only: "official" for our
                                   -- own apps, "verified" for apps we've checked
    icon = { ... },                -- optional: 4x2 icon, see Phoenix OS's tools/mkicon.py
    iconBig = { ... },             -- optional: 6x3 icon for big screens
},
```

When a new version comes out, bump `version` (or the file `versionUrl` points at) and Phoenix OS shows it under **Updates** in the store.

## How apps run

Apps install into `/opt/<id>` and appear under **Start → Programs**. Only administrators can install, update or remove them; everyone can run them. They run in their own window, sandboxed with the permissions of whoever opened them, so:

- Save your app's files under the user's home folder (`/usr/<name>/`), not the root of the disk. `phoenix.user()` gives the name; `phoenix` is only there on Phoenix OS.
- `settings.save()` already goes to the user's own settings file on Phoenix OS.
- Leave updating to the store: don't overwrite your own file when installed in `/opt`.

## Checking the list

`apps.cfg` goes live on every Phoenix OS computer as soon as it's pushed, so check it first:

    lua tools/check.lua

GitHub also runs this check on every push and pull request (Actions tab). If it ever fails,
fix the list straight away. Phoenix OS keeps showing the last list that worked until then.

