# Tools

32 tools, each named for its area and what it works on, such as `scene_node`. A tool
that does several related things takes an `op`. An unknown op or argument is refused with the
valid set listed. Generated from the server.

Every call takes `projectPath`, the project folder's absolute path, except `debug_control`, `debug_objects`, `debug_state`, `editor_launch close`, `editor_launch rebind`, `editor_launch restart`, `editor_status`, which take none. The `debug_*` calls among them answer about the game this server
started or the editor is playing, and the `editor_*` ones about the editor on this server.

A call naming neither `projectPath` nor `pid` goes to the game this server started or is playing, named under `answeredBy` when others run too. Failing that, it goes to the only game running. Otherwise the call is refused. The refusal names every game and the argument that tells them apart: `pid` within one project, `projectPath` across projects. A game another live server started is never answered for: the call is refused with that server's project folder.

An argument a tool does not declare is refused rather than ignored. Answers are read from the
engine after the change, not echoed from the request. Engine stderr comes back under
`engine_messages`.

## Calls a CI job can make

These answer from a short-lived headless engine: no editor window, no running game, and no
process or port outliving the answer.

- `editor_classes` (query, info, inheritance)
- `project_dependencies`
- `project_export` (list, add_preset)
- `project_import` (status, options, set_options, uid, refresh_classes, refresh_uids, reimport)
- `project_settings` (get, set, unset, add_autoload, remove_autoload, set_main_scene, add_input_action, remove_input_action, enable_plugin, disable_plugin, add_audio_bus, remove_audio_bus, set_audio_bus_effect, set_audio_bus_volume, rename_audio_bus, set_audio_bus_send)
- `script_edit` (create, modify)
- `script_info` (structure)

Most of these still write to the project, so a CI job checks with the reading ops.

`scene_create`, `scene_node`, `scene_signal`, `scene_animation`, `scene_tree` and `resource_edit`
go through the editor when one serves the project and through a headless engine when none does.
`project_info`, `project_search`, `project_test` and `script_diagnostics` need no editor either.
A CI job can call all of them, and checks with the reads among them. `editor_run check` boots the
project in a headless engine of its own, so a CI job can call it too. The other `editor_*`
calls, and the `debug_*` and `runtime_*` ones, act on an editor or a running game.
`editor_run start` starts a game with no editor open. `debug_breakpoint` holds breakpoints until
a game runs.

`project_settings get` with `from: "editor"` asks the open editor instead of the file and
starts no engine. A CI job leaves it alone, because there is no editor on a build machine and
the call is refused rather than answered from the file.
`scene_create save` with `from` set to "editor" saves the editor's copy of a scene and is refused the same way.

## Editor or headless engine

For `scene_create`, `scene_node`, `scene_signal`, `scene_animation` and `resource_edit`.

Goes through the editor when one serves the project, and otherwise through a headless engine. writtenBy (readBy for a read) says which.

The headless engine runs every script of the file, where the editor runs only tool scripts. What a script changes as the file loads or as a property is set is put back before anything is saved. A file where that cannot be done, such as a scene whose script does not compile, is refused with nothing written. Each file the written one refers to is named by its uid, as the editor names it. Each engine start gives the cache the uid of every file in the project, so a file made by an earlier call is named by its uid too. Only a file made and referred to inside one engine run has no uid in the cache yet, and is named by path. namedByPath lists it with the call that scans it. An editor of the project that is running and has not reached this server yet is waited for.

## What a scene write also saves

For `scene_create`, `scene_node`, `scene_signal` and `scene_animation`.

A scene is saved as the engine holds it once loaded. One not last saved by an editor can gain or lose lines on any node, and alsoSaved lists each.

One property can set others as it loads: anchors_preset gives a centred Control both grow directions. alsoSaved lists each line as {node, property, was, saved}, on any node the scene held, those inside an instance included. It has no was where the file set nothing, and no saved where it now sets nothing. What a set moved on its own node is under alsoChanged instead. A node the call adds and the format lines (header uid, load_steps, unique_id, an ext_resource uid) are not listed. The scene loads as it did, and only its text changed.

## What a headless engine also does

For `project_info`, `project_dependencies`, `scene_create`, `scene_tree`, `scene_node`, `scene_signal`, `scene_animation`, `script_diagnostics`, `resource_edit` and `editor_classes`.

Headless, it updates .godot's class list and starts autoloads.

classesRebuiltFirst names the classes added, and is left out when none was missing. The autoloads start once the call has answered.

## project_info

Reads a project's name, main scene, Godot version and file counts. Call it first in an unfamiliar project.

Changes nothing.

The call needs `projectPath`.

Arguments:

- `include` (array of strings): Extra sections. health and validation compile every script and report broken scripts, files and connections, unknown input actions and export problems.
- `findProjects` (boolean): List the projects under projectPath instead.
- `addonClasses` (array of strings): For classes: folders under res://addons to list rather than count.
- `preset` (string): The export preset for validation.
- `detail` (one of summary, full): full adds a fix for each validation finding. Needs validation in include.

### project_info answer

Assets are images, fonts, sound, models, video and shaders, and other counts every remaining file. No count includes the .import and .uid files beside others, or the addons gdharness installed. Nor does one include a file in a folder holding a .gdignore or its own project.godot, or one behind a link out of the project. classes lists each class_name with its script, read from the files. Those an addon declares are counted per addon under inAddons, unless addonClasses names the addon. input_actions lists the project's actions with their events, and an engine ui_ action only when the project rebinds it, as engineAction. export_presets marks as runnable the one preset of its platform the editor's one-click deploy uses. health and validation name each script that fails with its first error, and each missing file a scene, resource or script refers to. They name each input action a script reads by a literal name that nothing defines, with every line reading it. They name each scene connection whose method or signal the node at its end lacks, or whose argument count does not fit. health answers a score out of 100 and a grade, and a failed check can still grade A. Notes such as TODO under addons/ are left out.

## project_settings

Reads and changes project.godot and the audio bus layout, through the editor when one is open. Use it, not hand edits.

Can overwrite, remove or end what is there, through every op but `get`, `create_project`, `add_autoload` and `add_audio_bus`.

Every op needs `projectPath`.

Operations (`op`):

- `get` (takes `setting`, `scope`, `from` and `prefix`): one setting, or all under prefix.
- `create_project` (takes `name`): a new project in the folder projectPath names.
- `set` (needs `setting` and `value`, takes `scope`).
- `unset` (needs `setting`): back to the engine default.
- `add_autoload` (needs `name` and `path`, takes `enabled`, `index` and `global`).
- `remove_autoload` (needs `name`).
- `set_main_scene` (needs `scenePath`).
- `add_input_action` (needs `actionName` and `events`, takes `deadzone`): add an input action, or rebind one.
- `remove_input_action` (needs `actionName`).
- `enable_plugin` (needs `pluginName`).
- `disable_plugin` (needs `pluginName`).
- `add_audio_bus` (needs `busName`, takes `parentBusIndex`).
- `remove_audio_bus` (needs `busName`): its senders go on to where it sent.
- `set_audio_bus_effect` (needs `busIndex`, `effectIndex` and `effectType`, takes `enabled`): put an effect in a bus slot.
- `set_audio_bus_volume` (needs `busIndex`, takes `volumeDb`, `mute`, `solo` and `bypassEffects`): volume, mute, solo or bypass.
- `rename_audio_bus` (needs `busName` and `newBusName`): sends to it follow.
- `set_audio_bus_send` (needs `busIndex` and `sendTo`).

Arguments:

- `setting` (string): Such as "display/window/size/viewport_width".
- `scope` (one of project, editor): Default project. editor: this user's Editor Settings, shared by all their projects.
- `from` (one of disk, editor): disk (default) reads project.godot, editor asks the open editor, unsaved changes included.
- `prefix` (string): Every setting starting with this, such as "debug/gdscript/warnings/".
- `value` (any): Fitted to the registered type: an enum name or number, vectors {"x": 1, "y": 2}, a colour "#ff8000". Infinity is {"_type": "float", "value": "inf"}, and "" writes an empty string. An undeclared setting is written as given, so tag a packed array {"_type": "PackedStringArray", "value": ["res://a/"]}.
- `name` (string): add_autoload replaces one of the same name. create_project: the game's name, default the folder's.
- `path` (string): A script or scene.
- `enabled` (boolean): set_audio_bus_effect: whether the effect is on, a kept one too. Default true. add_autoload refuses false.
- `index` (integer): Load order, from 0.
- `global` (boolean): A global variable. Default true.
- `scenePath` (string): Such as "scenes/main.tscn".
- `actionName` (string): Such as "jump".
- `events` (array of objects): Each event is bound to every device.
- `deadzone` (number): Default 0.5, or the rebound action's.
- `pluginName` (string): Folder under addons/.
- `busName` (string): Bus name. add_audio_bus: the new one.
- `newBusName` (string): Sends follow, and every scene and resource line giving a node the old bus is rewritten. A script naming it in a string is left as it is and listed under namedInScripts.
- `sendTo` (string): A bus name, which must come before this bus.
- `parentBusIndex` (number): Index the new bus sends to. Default 0, Master. It goes right after, so every later bus moves one along.
- `busIndex` (number): Bus index.
- `effectIndex` (number): Bus slot: an effect of another class is replaced and one of the same class stays with its settings. One past the last adds.
- `effectType` (string): Such as "AudioEffectReverb".
- `volumeDb` (number): Decibels.
- `mute` (boolean): false unmutes.
- `solo` (boolean): Buses not soloed go silent.
- `bypassEffects` (boolean): Skip its effects.

### project_settings answer

get answers exists, true for any setting the engine knows. at_default is true when the value is the engine's own default and so has no line in project.godot. default_value is that default, given when the value is not at it. overrides is the value each feature's override holds. Each setting under prefix carries at_default too, and default_value when it is not at it.

get of a setting with no engine default, such as an input action the project added, has no at_default. An override answers override_of, its base setting. One project.godot does not set answers exists false with holds, the base setting's value. A setting an override file sets is answered with the project's value and overridden_in, the file and the value a run reads.

set answers old_value and new_value. was_new is true when project.godot did not set the setting before. was_default is true when what it held was the engine's own default, which old_value then is. It adds overrides with overridesNote when a feature's override still replaces the setting, and overriddenNote when an override file does. A set that writes nothing answers unchanged true and saved false.

With scope: editor, get and set work on Editor Settings through the connected editor, which every project of this user shares. set answers old_value, new_value and a note saying so, and writes only a setting the editor already has. Give old_value to set again to put it back.

unset answers removed, old_value and default_value, the value that holds now. default_value is null for a setting the engine does not declare. unset of an override, such as name.feature, also answers override_of and holds, the base setting's value that builds with the feature now read. On a setting the file does not set, unset answers removed false. Its note names the nearest settings when the engine does not declare it either.

add_input_action on an existing action replaces its events, and its deadzone when one is given, and answers was_new false with old_events and old_deadzone. add_autoload on a name already registered replaces its entry and answers action updated with old_path.

rename_audio_bus answers resent, the buses sending to the old name. rewritten lists the scene and resource lines giving a node the old bus. namedInScripts lists the scripts naming it in a string, which are left as they are. add_audio_bus lists every bus after the new one moves.

add_autoload with index answers autoloads, the names in their new load order. create_project writes project.godot and a .gitignore, and refuses a folder that already holds a project.

Every write changes only the lines of the settings it names, apart from the header comment and config_version. An enabled plugin's code loads on the editor's next start. editorNote, on any write, is an editor that could not take the write, or one on another release's addon that was not asked. That editor still holds the old values until editor_launch restart.

## project_search

Searches project files, one entry per matching line, or lists them when query is left out. Skips dot names, gdharness's addons and folders with a .gdignore or their own project.godot.

Changes nothing.

The call needs `projectPath`.

Arguments:

- `query` (string): Left out: list the files under path.
- `path` (string): Folder or file, such as "res://src". Default the whole project. A listing needs it.
- `fileTypes` (array of strings): Such as ["gd", "tscn"]. Default every text file.
- `regex` (boolean): query is a regular expression. Default false.
- `caseSensitive` (boolean): Default false.
- `maxResults` (integer): Default 100 matches, or 500 files listed.

### project_search answer

A listing answers files, their total, and truncated. It leaves out .uid and .import unless fileTypes names them. total_matches counts the matching lines, however often each holds the query. Past maxResults truncated is true, and the summary still counts the whole search. A line cut to the 400 characters around its first match carries shownFrom, the column they start at. Its lineLength is the length of the whole line. not_searched names each skipped folder or link the search passed. Among them are a link out of the project and one to a folder the search is inside. A path naming a skipped folder is searched as asked, and note says the whole-project search steps over it. When no file searched has one of fileTypes, note names the extensions there are.

## project_dependencies

Lists what a resource depends on, or what depends on it, and reports on the whole project's references. Use it before moving or deleting a file.

Changes nothing.

Every op needs `projectPath`.

Operations (`op`):

- `list` (default, needs `resourcePath`, takes `direction`, `depth`, `includeBuiltin` and `fileTypes`): one file, by direction.
- `unused`: files nothing reaches.
- `map` (takes `resourcePath`): which scripts use and connect to which, and loops.

Arguments:

- `resourcePath` (string): In the project, such as "sprites/hero.png".
- `direction` (one of forward, reverse): forward (default): what it loads, as a tree. reverse: every file referring to it.
- `depth` (integer): forward: levels. Default unlimited, which can be huge: try 2 or 3.
- `includeBuiltin` (boolean): forward: also list res://. files, such as under .godot. Default false.
- `fileTypes` (array of strings): reverse: extensions to read, such as ["gd", "tscn"]. "godot" is project.godot. Default all that can name a resource.

### project_dependencies answer

forward lists each file this one loads or names by its path. Its kind is ext_resource, extends, preload, load or include. It is path for a path only written in a string, which the file may never load. A reference closing a cycle is marked circular, with the cycle under circular_references. A script's dependencies include every script whose class_name it uses, marked by_class, and the script of every autoload it names, marked by_autoload.

forward follows an ext_resource whose uid names another file than its path to that file, as the engine loads it, with the path under stale_path. One whose uid names no file is followed by its path, with the uid under unknown_uid. A load or preload of an unknown uid is listed under that uid as missing. A shader's #include is followed relative to the shader.

forward marks a file the depth stops at with beyond_depth, how many files it names that were not walked. A file's dependencies are listed at its first entry, and later entries carry dependencies_listed_above. summary.total_dependencies counts each file reached once, and total_references counts the entries in the tree. missing names each file referenced that does not exist, with the files referring to it.

reverse lists every file that refers to this one and how, for a file that is gone too, answered with exists: false. A file claiming the same uid is listed under shares_uid, since the engine loads only one file per uid. summary.in_code counts only the kinds below that are uses, which is the number to read when asking whether anything still uses this.

reverse kinds that are uses: ext_resource, extends, preload, load, include and path by path, with stale_path or unknown_uid as forward has them. setting, plugin, export_preset and import mark one in project.godot, a plugin.cfg, export_presets.cfg or an import sidecar. class_name and autoload mark a use of the declared name.

reverse kinds that are not uses: doc, a name in a ## comment, and comment, one in ordinary prose. stale_path is not a use either, an ext_resource naming it by a path the engine does not load.

unused lists under unused the scripts, scenes, resources, shaders and imported assets that nothing reaches from project.godot, the config and data files, addons, tests and editor scripts. onlyNamedByUnused names the unused files referring to one, and doubt a script building a path that could name it. They are candidates to check, not a verdict.

map answers uses, what each script loads or names, signals, the connections scenes save with the scripts at both ends, signalsInCode, connect calls on an autoload or class, and loops, the groups of files that reach each other. resourcePath narrows it to one file.

## project_import

Imports assets and reads or changes import settings. reimport and set_options import every file that is behind, not only resourcePath. An open editor scans the project first. search_assets and fetch_asset get CC0 assets from Poly Haven and ambientCG over the network.

Can overwrite, remove or end what is there, through `set_options`, `reimport` and `refresh_classes`.

Every op needs `projectPath`.

Operations (`op`):

- `status` (takes `resourcePath` and `includeUpToDate`): what is outdated or failed, and why.
- `options` (needs `resourcePath`): one resource's import options.
- `set_options` (needs `resourcePath`, takes `options`, `importer`, `reimport` and `timeoutMs`): change options or importer, then reimport.
- `reimport` (takes `resourcePath`, `force` and `timeoutMs`): what status lists, or resourcePath.
- `uid` (needs `resourcePath`): one file's UID, or null.
- `refresh_uids` (takes `resources`): write every script and shader's .uid and fill the uid cache.
- `refresh_classes`: rewrite the class list from class_name on disk.
- `search_assets` (needs `query`, takes `kind` and `maxResults`): find free CC0 textures, skies and models.
- `fetch_asset` (needs `asset`, takes `resolution` and `into`): download one into a new folder.

Arguments:

- `resourcePath` (string): In the project, such as "sprites/hero.png".
- `includeUpToDate` (boolean): List current ones too. Default false.
- `options` (object): Keyed as in the .import file, {"compress/mode": 1}. Number keys are digit strings, and opentype_features also takes a tag: {"opentype_features": {"liga": 0}}.
- `importer` (string): Such as image. Options first go back to its defaults.
- `reimport` (boolean): Default true.
- `query` (string): Words, all of which must match.
- `kind` (one of texture, hdri, model): Default all.
- `maxResults` (integer): Per library. Default 10.
- `asset` (string): As search_assets answers it.
- `resolution` (one of 1k, 2k, 4k, 8k): Default 1k.
- `into` (string): A new folder. Default res://assets/<id>.
- `resources` (boolean): Also give each .tscn and .tres without a UID one, in its header. Default false.
- `force` (boolean): Even what is current. Default false.
- `timeoutMs` (integer): Wait for the editor. Default 300000.

### project_import answer

options answers remap, deps and params as the .import file holds them, so an enum option such as compress/mode is its number. Godot's documentation of the importer says what each number means.

reimport is answered from a second status read. reimported lists what is current now, and notReimported what is not. Each has one entry per status and reason, with the paths sharing them. via says which of the two did the work. When nothing needed reimporting, the two lists are empty, a note says so, and there is no via.

importedByTheScan names what the editor's scan imported first. On a reimport of one resourcePath, alsoImported names the others it imported. wroteInProject names, by source, what an import wrote into the project itself rather than under .godot. An example is the .translation a CSV gives each language, which version control sees and internationalization/locale/translations names.

The import gives every script without a .uid sidecar one, as the editor's scan does. uidsWritten names those scripts. uidsWrittenInAddons counts the ones inside an addon, per addon. A whole-project reimport also answers missingSource, the .import files whose source is not beside them. It is there even when nothing needed reimporting, empty when there are none. One resourcePath leaves it out. stillImporting is an editor that had not finished within timeoutMs.

status judges by content, with the checks the editor makes before a reimport. It finds a sidecar changed since its import, or one with no uid or written for another file. It finds an output under .godot/imported that is gone (missing_outputs) or changed, and a source whose hash differs from the recorded one. A glTF scene built before an image it names was imported is named under imported_without. failed is an import that failed, which the editor never retries on its own.

set_options answers changed, each option written as {was, now}, and unchanged_options, the ones already holding the value. Nothing is written or reimported when none changed. Its reimport is answered under reimport as op reimport answers. A dictionary option keyed by numbers takes its keys as strings of digits. A font's opentype_features also takes a four-letter OpenType tag, so {"opentype_features": {"liga": 0}} turns ligatures off.

refresh_classes answers added. For a running editor it also answers three lists. unseenByEditor is a class it cannot resolve, and heldBehindInEditor one it holds from an older text. lostSinceLastRebuild is one the editor's own save dropped from the cache, until it restarts. staleInThisEngine names a class the rebuild added that the autoloads' engine did not know.

refresh_classes's twiceDeclared names a class several scripts declare, so rename it in all but one. unreadableList says the old list could not be read and every class was added.

refresh_uids names under uidsCreated the sidecars it made, and under uidsCached the files the cache newly took. stillWithoutUid names the ones the engine would not import. It writes no scene and no script, unless resources is true. Then the header of each scene and resource outside addons that has no UID gets one, named under resourcesStamped.

search_assets names under unreachable a library that did not answer. fetch_asset writes SOURCE.txt naming the source and licence. It keeps only image, sound, model and text files, and dropped names the rest. A Poly Haven texture comes as a glTF with its maps.

## project_export

Exports builds, runs an Android one on a phone and manages export presets. A secret option is never answered. set_preset writes one to .godot/export_credentials.cfg, and remove_preset takes the preset's out of it. Removing the runnable preset makes the next of its platform runnable.

Can overwrite, remove or end what is there, through every op but `list`, `device_log` and `add_preset`.

Every op needs `projectPath`, and takes `preset`.

Operations (`op`):

- `list`: the presets.
- `run` (needs `preset` and `outputPath`, takes `debug`, `showWindow` and `pack`): import what changed, then export.
- `deploy` (needs `preset`, takes `outputPath` and `device`): install and start on an Android device.
- `device_log` (needs `preset`, takes `device`): the Android app's log.
- `add_preset` (needs `preset` and `platform`, takes `outputPath`): add to export_presets.cfg.
- `set_preset` (needs `preset`, takes `outputPath`, `exportFilter`, `files`, `includeFilter`, `excludeFilter`, `customFeatures` and `options`): change path, filters and options.
- `remove_preset` (needs `preset`).

Arguments:

- `preset` (string): Preset name. add_preset: the new one. list: also answers its options.
- `platform` (one of Windows Desktop, Linux, macOS, Android, iOS, Web): Platform.
- `outputPath` (string): In the project. run: where to write, creating folders. deploy: the .apk, else the preset path. add_preset, set_preset: the path the preset stores.
- `device` (string): Serial from adb devices, needed when several are connected.
- `debug` (boolean): Default false.
- `showWindow` (boolean): Linux and macOS: allow the editor window that baking shaders shows.
- `pack` (boolean): Resources only, a .pck or .zip by outputPath, with no templates. Not with debug.
- `exportFilter` (one of all_resources, scenes, resources, exclude): All but all_resources use files. scenes and resources leave out a file named only in a string or by class_name.
- `files` (array of strings): res:// paths for exportFilter.
- `includeFilter` (string): Non-resource files to add, comma-separated, such as "*.json, data/*".
- `excludeFilter` (string): Comma-separated, such as "*.txt".
- `customFeatures` (string): Comma-separated feature tags.
- `options` (object): Platform options, such as {"binary_format/embed_pck": true}. An enum takes the name the dialog shows, or its number.

### project_export answer

add_preset writes the keys the editor's Project > Export writes for a new preset. It writes every option a new preset of its platform shows, at its default. It makes it the platform's runnable preset when the platform has none. set_preset answers under changed what each value held before and holds now, and under unchanged what already held the value given. saved is false when nothing changed, and nothing is written when any of it is refused. Option names are the exporter's own, as the Export dialog's Options tab shows them, such as binary_format/embed_pck. An enum takes the name the dialog shows or its number. Some options show only while another is on, such as codesign/identity behind codesign/enable. Such an option is taken when the preset has that one on or the same call turns it on. A secret option, such as a signing password, is written to .godot/export_credentials.cfg, where the editor keeps secrets out of the committed file. A file an option names that is not there is written and listed under missing_files, or for a secret under secretsNamingNoFile. exportFilter's dependencies are what the engine counts as them. A file named only in a string, such as a scene path in an exported property, is left out of the export. So is a script reached only by its class_name, though project_dependencies lists both. remove_preset names under runnableNow the next preset of the platform that becomes runnable, or null, and takes a secret the preset held with it. A preset op answers where this engine's export templates belong and whether the preset's platform has them, and list says so for every preset. An editor open on the project does not see a preset added this way until it restarts. run names under importedFirst what it imported first. A preset with shader_baker/enabled on, whose platform draws with Forward+ or Mobile, is exported by an editor. That editor draws with the renderer the platform uses, named under bakedWith, since a headless one bakes no shader. On Windows that editor draws out of sight. Elsewhere its window shows, which showWindow allows. run answers bytes, the size of the output. alsoWritten is what the export wrote beside it, such as the .pck a Windows or Linux build needs. Its entries are the newest two hundred distinct errors and warnings it printed. One printed more than once carries times, and errors and warnings count them. exported is true only when this run wrote the output and printed no error. deploy installs an Android preset's .apk over adb, restarts the app, waits five seconds and answers its log alone, the newest 200 lines, with running false when the app is gone. device_log reads that log again without touching the app.

## project_test

Runs gdUnit4 or GUT suites and answers every case that did not pass. Needs addons/gdUnit4 or addons/gut. It first updates .godot's class list and imports what is behind. The run's user:// is its own and is deleted after, but on macOS it is the player's. A suite needing a window shows one on Linux and macOS.

Writes under `.godot` and adds `.uid` files. Changes no script or scene.

The call needs `projectPath`.

Arguments:

- `path` (string or array of strings): Directory, suite file or a list. Default tests and test. "tests/suite.gd:test_name" runs one case.
- `runner` (one of gdunit4, gut): Which suites to run when the project has both addons. Default gdunit4.
- `ignore` (array of strings): Leaves out "suite", "suite:test" or "suite:test:N" (row, from 0). suite is the file name without .gd, so a bare test name leaves out nothing.
- `tests` (array of strings): Only these: "test_name" or "suite:test_name".
- `engineArgs` (array of strings): Such as ["--verbose"].
- `failFast` (boolean): Stop a suite at its first failure. Default false.
- `timeoutMs` (integer): Kills the run this long after engine start. Also the longest slot wait. Default 600000.
- `printed` (string): Return, under printed, output lines containing this, ignoring case.

### project_test answer

passed is the verdict to read. failed has one entry per case that did not pass, with its first report as message and detail. failures counts the cases that failed an assertion, and errors the cases that hit an error. A case that did both counts in both. suites lists only the suites with something to say, and suitesPassed counts the rest.

A case in failed with more than one report has them all under reports, in the order the case met them. A case can fail several assertions and then stop on a runtime error, which makes its status error. Identical reports fold into one with times. At most twenty different ones are kept, and reportsLeftOut counts the rest. Past a million characters the largest cases keep only their first message (failedWithoutDetail).

A suite has something to say when a case failed, erred or was skipped, a hook failed, it left orphans, or an error was undeclared or declared and not printed. hookFailures is a before() or after() that failed, with its suite, line and whole message. failures and errors count cases and leave it out, so the verdict names it as failed hooks. The cases after a failed before() still run and are counted.

exitCode is the engine's own exit, gdUnit4's code for what it saw (100 a case failed, 101 only warnings, 105 script errors it detected). It is 0 beside passed false when the run is failed for something gdUnit4 does not judge, such as an engine error no suite declared. leakedAtExit is the engine's lines saying it exited still holding objects, resources, memory pages or a server's RIDs, which fail the run too. Its note names any script of the project Godot itself never frees. On a run with engineArgs ["--verbose"] it names what the engine held.

A run whose every case passed is still not called passed when it printed a script error no case failed on. gdUnit4 fails a case only on the script errors its logger sees, and it cannot see a stack overflow. uncaughtScriptErrors lists those errors, which are under engineEntries too, by index with detailUnder. It lists twenty at most, and uncaughtScriptErrorsOmitted counts the rest. One raised inside assert_error(...).is_runtime_error is the test's own and is not listed. None are when the project turns off gdUnit4's report/godot/script_error setting, and a suite declares them all the same.

engineEntries holds each engine message once, with times saying how often it was printed. One that points at a project script has its script, line and function, as editor_output's entries have. An engine message keeps the frames above gdUnit4, not the twenty inside it. In a backtrace that repeats, as a recursion's does, each repeated frame or cycle of frames is written once. It names the frames it covers and how many times.

undeclaredErrors lists each engine error no suite declared in its GDHARNESS_EXPECTED_ERRORS constant, with the suite and the case that printed it. An engine warning missing from GDHARNESS_EXPECTED_WARNINGS is listed too, marked warning true. An undeclared error or warning fails the run, whether or not gdUnit4 failed the case. With report/godot/push_error on, gdUnit4 also fails the case on each one, declared or not, and the note names those cases. One printed inside assert_error(...).is_push_error(...) or is_push_warning(...) passes there, and is declared all the same.

declaredNotPrinted lists each declared error or warning its case did not print. A declared text must be the whole line after ERROR: or WARNING: and its space. A longer line its case printed holding the text is named under printedInstead. Either fails the run, and each suite holding one is listed with its count. engineErrors is every engine error the run printed but those a suite declared. A line of a skip reason the report holds is its text, never an engine error or warning.

orphans is the total of the orphan nodes gdUnit4 counted. Each suite that left some has its count, and a warning saying how to free them, under warnings. left names each case that left some and the nodes, by class, name and script. A hook's are under before or after, or the one value "before or after" where no case began. gdUnit4 decides its verdict on orphans and keeps them out of its report, so they are read off what it printed.

scriptErrors holds the errors in full of a script that did not load, or of an autoload that did not compile. A script that does not load stops gdUnit4 before any suite runs, and an autoload that does not compile stops the run at once. The scripts that failed only because one they depend on did are listed by path under failedThroughDependency.

A script in failedThroughDependency can fail on a class whose own script has a parser error, which gdUnit4 never names. Then the engine checks that script, and its error comes first, with the class it declares under declares. followFromUnresolved keeps apart the errors a script has only because that class did not resolve, which the engine reads as Variant.

time is gdUnit4's own sum of the seconds its cases took, from its report. tookMs is the whole call in milliseconds, from the class rebuild to the engine's exit. tookMsBy splits it into the class rebuild (classes), the import after it (import) and the engine running the suites (engine). Each holds any wait for the editor's scan. classes and import hold any wait for another engine importing the project, and engine any wait for an engine slot. Within engine, engineStart is what the engine spent before its first suite, and engineCompile the part of it compiling the suites, which no case's time holds.

gdharness test judges a run the same way. A call that waited a second or more for engine slots, or for another engine of its project, in all has an engine_slot_wait block giving waitedMs and a note saying what it waited for. A run that ends without a report, at its timeout or otherwise, answers suitesFinished, suitesFailing with their failed cases, and suiteRunning, the one it was in. A suite that prints more than the 128 MiB a log may hold ends the engine, and the verdict names that suite. printedCapped names each list the answer cut and how many entries it left out. previousRunCut is a run a client cut off, kept in the project and carried by the next project_test there.

classes is the class rebuild's answer. The classes each addon declares are counted under addedInAddons and changedInAddons rather than named. classes.lostSinceLastRebuild names a class the rebuild puts back that the cache had after the last rebuild. The editor loses it by writing its shorter list over the file on every save until restarted. uidsMissing names each suite the run ran with no .uid beside it, with uidsNote.

engineNote names the engine the run used and its version, when it was not this server's. A project other than the server's own runs the engine its harness config names under GODOT_PATH. importedFirst names the files imported before the run because their import was behind, and uidsWrittenFirst the scripts given a .uid. importTookMs is outside the run's time limit.

A user:// of its own is made for the run on Windows and Linux and goes when the run ends. On macOS the engine reads user:// off HOME, so the run writes to the player's own, and savesNote says so. A client sending a progress token is told as each suite finishes, and at least every twenty seconds.

A suite needs a window when it declares const GDHARNESS_NEEDS_WINDOW: bool = true, when a class constant of that name is true, or when it calls scene_runner and declares nothing. One declaring const GDHARNESS_ACCESSIBILITY: bool = true needs one too, and its engine starts with --accessibility always. A run holding one has a window, at the size project.godot gives its viewport and with no sound, and windowed is true. On Windows the window is on a desktop of its own. On a machine with no display such a run is headless, windowed is false, and windowNote says so.

windowNote names the suites that needed a window. It also names any suite saying it runs headless whose every case was left out of a run that had a window. engines is 2 when the set mixed windowed and headless suites and ran as two engines, the windowed one first. The answer then has the counts and lists of both, and arguments the command line of each engine under windowed and headless. hung and timedOut are true when either engine was, and an engine that wrote no report has its explanation as a text part before the answer.

timeoutMs is one limit for the whole call, so the second engine gets what the first left of it. With under 5000 ms of it left the second engine is not started, suitesNotRun names its suites, and engines is 1. The verdict gives the milliseconds left and the 5000 an engine needs to start. The note says the windowed suites ran and the headless ones were not started. A call cut off keeps for previousRunCut the suites the windowed engine finished and the suites not yet run.

An entry of path that is not there is left out and named under missing, and such a run is never called passed. A script that declares test_ functions and does not extend GdUnitTestSuite is refused when named, and named under notSuites in a directory run whole. A case asked for by name in a script that is no suite is answered as not run. With GDHARNESS_SUITE_FILES_ONLY set, a directory is refused with the suite files under it.

A case declared in a suite that passed and that gdUnit4 never ran comes back under testsNotRun. A row it skipped for data that does not fit the case comes back under rowsMismatched. A case it cannot run as declared (a parameter nothing fills, or a fuzzer after a setting) comes back under casesUnrunnable. A case, row or suite skipped with do_skip never ran and comes back under casesSkipped, with the skip_reason it was given. Each has the reason gdUnit4 wrote in its report, as written. A suite skipped whole is listed case by case.

A case that failed and then passed on a retry, with the flaky check of gdUnit4 on, keeps the failure gdUnit4 wrote into its report, so the case and the run are failed. A suite asked for that never started or never finished fails the run too, named in the verdict.

An ignore entry that named a case which ran all the same comes back under ignoreNotApplied, with the form that would have left the case out. Every case the list left out comes back under ignored as suite_name:test_name, and every row as suite_name:test_name:N. An entry naming no suite, case or row under path comes back under ignoreUnmatched.

A run killed at the limit answers timedOut and silentForMs, how long it had printed nothing. It is called hung only when that was half the limit, or thirty seconds of a longer one. Otherwise it was still running and wants a longer timeoutMs or a narrower path. The limit is counted from the engine starting, and the class rebuild and any import before it are outside it, though tookMs counts them. Waits for engine slots share the limit, and past it nothing runs and the call says so.

With failFast the counts cover only what ran, and notRun counts the cases left. printed holds the lines matched, ignoring case, in the text and the backtrace, at most 200, the newest kept. printedOmitted counts the rest.

GUT suites run when the project has addons/gut and no addons/gdUnit4, or when runner is "gut". What is said above of gdUnit4's exit codes, reports, orphans, declared errors and skips is gdUnit4's alone. A GUT run fails on a failed case, a pending one (casesSkipped), any script error (uncaughtScriptErrors), a case GUT never ran (testsNotRun) or no report. A folder is searched for suite files named as .gutconfig.json's prefix and suffix say, and that file cannot narrow what was asked for. failFast is gdUnit4 only. gdharness test runs GUT suites too, with --gut where both are installed.

## scene_create

Creates or saves a scene file. Add nodes with scene_node. create makes any missing folder of the path.

Can overwrite, remove or end what is there, through `create`, `save` and `save_as`.

Every op needs `projectPath` and `scenePath`.

Operations (`op`):

- `create` (default, takes `rootNodeType`, `rootNodeName`, `inherits` and `script`): a scene with one root node.
- `save` (takes `from`): as the editor holds it, or as the file loads if closed there.
- `save_as` (needs `newPath`): save a copy.

Arguments:

- `scenePath` (string): Such as "scenes/main.tscn".
- `rootNodeType` (string): Class or class_name. Default Node.
- `rootNodeName` (string): Default the class name.
- `inherits` (string): A scene to inherit, such as "parts/crate.tscn". Not with rootNodeType.
- `script` (string): Attached to the root.
- `newPath` (string): An existing file is refused.
- `from` (one of editor): editor opens a closed scene in the editor and saves it there.

### scene_create answer

create names a folder it made under madeFolder. It names the root as scene_node get names a node. rootNodeType is its engine class, scriptClass its class_name, and script the script it carries. A root made from a class_name is made as that script's base with the script attached. With inherits, the root is an instance of that scene, so changes there reach it. The answer names the scene under inherits. A save of a scene open in the editor saves the editor's copy, unsaved changes included. save with from editor opens a closed scene in the editor, and gives its @tool scripts and layout their frames. It then saves and closes it, and says so under openedFirst, or stillOpen when it could not close it.

## scene_tree

Lists a scene file's nodes: names, classes and hierarchy. Needs no editor. For a running game, runtime_inspect tree.

Changes nothing.

The call needs `projectPath` and `scenePath`.

Arguments:

- `scenePath` (string): Such as "scenes/main.tscn".
- `depth` (integer): 0 is the root alone. Default all.
- `includeProperties` (boolean): Properties that differ from a new node's. Default false.
- `includeDefaults` (boolean): Every stored property, about 80 on a Control. Turns includeProperties on.
- `from` (one of editor): editor reads the open scene, unsaved changes included.
- `className` (string): Only nodes of this class or class_name, subclasses included.
- `namePattern` (string): Only names matching, with * and ?, such as "Enemy*".
- `group` (string): Only nodes in this group.

### scene_tree answer

type is the engine class, and a node whose script declares a class_name names it under scriptClass. The nodes listed under an instance come from its file. Its editableChildren says whether this scene, or one it inherits, keeps values of its own for them. One saved as a placeholder answers placeholder true, with InstancePlaceholder as its type. The root of an inheriting scene names the scene under inherits. Every node that scene or one further down makes names its file under inheritedFrom. A node in any group answers groups, sorted, from this file and every scene it comes from. The engine stops reading at a node instancing a scene it cannot load, and notRead lists that node and every one after it. A node at the last level that has children says how many under childrenNotListed. With properties, defaultsLeftOut counts the defaults left out, and on a node another scene makes setHere names the properties this file sets. A TileMapLayer or TileMap whose cells the file sets answers cellCount and cellsListedBy, the scene_node get call that lists them. An editor serving the project answers and says whether it holds unsaved changes to the scene. With none, a headless engine reads the file without making its nodes, so no script of theirs runs. readFrom says editor or file. With from editor the scene has to be open there. The tree is what a save would write, and notSaved lists the nodes a save leaves out, as {path, type}. className, namePattern and group answer matches, a flat list in tree order, in place of tree, with matchCount. matches and notSaved hold 100 at most, and matchesNotListed and notSavedNotListed count the rest.

## scene_node

Adds, reads, changes, moves or deletes a node in a scene file, or runs GDScript against the scene. For a running game, runtime_inspect and runtime_invoke. set properties {"name": "Boss"} renames. A rename or a reparent rewrites the paths naming the node, here and in the scenes instancing or inheriting this one, saving an animation library kept in its own .tres. A delete rewrites none.

Can overwrite, remove or end what is there, through every op but `add`, `get`, `measure` and `duplicate`.

Every op needs `projectPath` and `scenePath`.

Operations (`op`):

- `add` (needs `nodeName`, takes `parentNodePath`, `nodeType`, `instancePath`, `preset`, `properties`, `placeholder`, `addGroups` and `index`): a node of class nodeType, or an instance of the scene at instancePath.
- `get` (needs `nodePath`, takes `from`, `global`, `bounds` and `includeDefaults`): class, properties, where values come from, cells, mesh facts.
- `set` (needs `nodePath`, takes `preset`, `properties`, `unset`, `editableChildren`, `placeholder`, `addGroups` and `removeGroups`): properties, groups, editableChildren, placeholder, any together.
- `measure` (needs `nodePath` and `toNodePath`, takes `from`): the offset and distance between two nodes.
- `duplicate` (needs `nodePath` and `newName`, takes `parentNodePath` and `index`): copies the subtree.
- `reparent` (needs `nodePath` and `newParentPath`, takes `keepGlobalTransform` and `index`): new parent, or new place among siblings.
- `delete` (needs `nodePath`).
- `change_type` (needs `nodePath` and `nodeType`): keeps name, children, script and matching values.
- `save_branch` (needs `nodePath` and `newScenePath`): the subtree becomes its own scene, instanced in place.
- `batch` (needs `operations`, takes `preview`): many edits, all or none.
- `set_tilemap_cells` (needs `nodePath` and `cells`, takes `layer`): tiles in a TileMapLayer or TileMap.
- `set_gridmap_cells` (needs `nodePath`, takes `gridCells` and `clear`): MeshLibrary items in a GridMap.
- `add_collision` (needs `nodePath`, takes `shape`): a shape from a MeshInstance3D's mesh. Again replaces it.
- `bake_csg` (needs `nodePath`): a CSG shape into a MeshInstance3D beside it.
- `set_multimesh` (needs `nodePath`, takes `mesh`, `instances` and `scatter`): the instances of a MultiMeshInstance3D.
- `bake_navigation` (needs `nodePath`): a NavigationRegion2D or 3D from the geometry under it, into the scene or the navigation resource's own file, which every scene using it shares.
- `run` (needs `code`, takes `from`, `save` and `timeoutMs`): run GDScript against the scene.

Arguments:

- `scenePath` (string): Such as "scenes/main.tscn".
- `operations` (array of objects): In order.
- `preview` (boolean): Write nothing.
- `nodePath` (string): From the scene root, such as "Player/Sprite2D". "." is the root.
- `toNodePath` (string): The other node.
- `from` (one of editor): editor reads the open scene, unsaved changes included.
- `global` (boolean): Position, rotation and scale with every parent applied.
- `bounds` (boolean): The box around the node and everything under it that has a size.
- `newScenePath` (string): Such as "props/crate.tscn". An existing file is refused.
- `parentNodePath` (string): add: the parent, default the root. duplicate: where the copy goes.
- `nodeType` (string): Such as "CharacterBody2D", or a class_name.
- `instancePath` (string): A scene to instance, such as "ui/panel.tscn".
- `nodeName` (string): The new node.
- `preset` (one of fire_2d, fire_3d, smoke_2d, smoke_3d, explosion_2d, explosion_3d, rain_2d, rain_3d, follow_camera_2d, follow_camera_3d, sun, sky, full_rect, center, top_bar): A ready-made set of properties, and on add the nodeType. properties win over it.
- `properties` (object): Keyed by Godot name. Vectors are {"x": 1, "y": 2} or {"_type": "Vector2", "x": 1, "y": 2}. A colour may be "#ff8000", an enum takes its name, "position:x" sets one component. A node property takes "../Player", a Resource a res:// path or {"_type": "CircleShape2D", "radius": 8}. A non-text-keyed map is {"_type": "Dictionary", "entries": [[key, value]]}. A whole number of 2^53 or more is {"_type": "int", "value": "9007199254740993"}. A "metadata/" key adds metadata, and null takes it off. A path such as "sources/0/0:0/0/probability" writes inside a built-in resource.
- `unset` (array of strings): Removes these from this scene's file, such as "modulate", leaving the source's value. An editor's next save writes an unset shader parameter back.
- `editableChildren` (boolean): On an instance: whether its children are editable. false drops the values and nodes added below it.
- `placeholder` (boolean): Save an instance as a placeholder (add with instancePath, or set).
- `addGroups` (array of strings): Groups to join.
- `removeGroups` (array of strings): Groups to leave. One it is not in is refused.
- `newName` (string): The copy's name. It keeps the children's connections.
- `newParentPath` (string): May be the current parent, to reorder.
- `keepGlobalTransform` (boolean): Default true: stays where drawn, as in the editor (a Control keeps position only). false keeps its own transform.
- `index` (integer): 0 is first. Default last, or right after the original for a copy under its parent.
- `includeDefaults` (boolean): Include default values. Default false.
- `layer` (number): TileMap layer. Default 0.
- `cells` (array of objects): A cell named twice takes its last entry.
- `code` (string): GDScript statements, run as a function body. return gives the result.
- `save` (boolean): Write the scene as the code left it. Default false.
- `timeoutMs` (integer): Default 5000.
- `gridCells` (array of objects): coords and to are {x, y, z}. to fills the box from coords.
- `clear` (boolean): Empty it first.
- `shape` (one of trimesh, convex, box, sphere, capsule): Default trimesh, for still geometry.
- `mesh` (string): A mesh file or MeshInstance3D. Default what it draws.
- `instances` (array of objects): Each {position, rotationDegrees, scale}, as {x, y, z}. Replaces all. Or scatter.
- `scatter` (object): Random places on onNodePath, or between min and max. A seed repeats.

### scene_node answer

get answers nodeType, the node's engine class, with scriptClass when its script declares a class_name. nodePath is its path from the root however it was named, and setHere the properties this scene's own file sets on it. valuesFrom is the scene every value outside setHere comes from, when another scene makes the node. An instance of another scene also answers instanceOf, editableChildren and placeholder. groupsHere is the groups this file puts it in, when another scene puts it in others.

get and measure say readFrom, editor or file. From the file, scripts run as the headless or editor instance runs them. global is {position, rotation_degrees, scale} with the scene placed at the origin, and a Control's size. bounds is {position, size, center, end, nodesMeasured} over meshes and other 3D geometry, or over Controls, sprites, polygons, 2D collision shapes and TileMapLayers. measure answers fromPosition, toPosition, offset and distance between the origins of two 3D nodes, or two 2D or Control nodes. layoutNote says a container arranges the node only in a tree, which from editor reads.

get's layers gives each layer mask (collision_layer, collision_mask, visibility_layer) as the layers it holds, {layer, name}, with the name project.godot gives the layer. placement is a Node3D's position, rotation_degrees and scale from its transform. Each list is answered only when it names anything. groups lists, sorted, every group a node is in, on a get, an add that gave addGroups and every set that changes them.

add and set answer each property given under properties as the node holds it once written. set answers each one unset under unset, and unsetNote names the scene an unset value now follows. An add with instancePath saves the node as an instance of that file, as Instantiate Child Scene does, and properties set its root.

add and set leave out of the file a value the node has without it, as the editor does. That is what the scene it comes from gives, or its default. notStored names it, and notStoredNote says what it follows now.

properties takes more forms than the listed ones. "script" is attached before the rest. An enum takes its number or its name, such as Add or BLEND_MODE_ADD. A map keyed by anything but text, such as Dictionary[Vector2i, int], takes {"_type": "Dictionary", "entries": [[key, value], ...]}. A "metadata/" key that is not there is added, and null takes it off, named under metadataRemoved.

Each value is read back once set, and one the engine changed or refused is refused with what it holds. A key reaching into a built-in resource, "sources/0/0:0/0/probability" on a TileSet or "lines/1/text" on a list of resources, writes inside it. Writing to the next element of a list the engine keeps by index makes it.

Every write answers alsoChanged, the other properties the engine changed in step, as {was, now}, such as a Control's offsets with its size. It also gives those a reparent changed to keep the node where it is drawn, or that the new parent sets. namesNoNode gives each node path written naming no node. sharedWith gives, for a property written through a resource built into the scene, each other {node, property} holding it, which changed too.

Every write answers setByScript, what a script that is not a tool set as a headless write ran, which the file does not hold. loadsAs gives a value the node's own script changes as the scene loads. outsideDeclared names a value outside the declared range, enum or flags, a file its filter does not take, or an alpha on a colour declared without one. Each is written as given.

A rename and a reparent rewrite the NodePath values and animation tracks naming the node, here and in the scenes instancing or inheriting this one. retargeted lists each rewrite and notRetargeted each one left, with the reason. followed names the other scenes rewritten, and notFollowed those left as they were, with why. A Node3D kept in place under a parent scaled unevenly ends up sheared, said under sheared.

scriptsNaming lists each script line that reads a node by the old path a rename, a reparent or a delete took. Each is {scenePath, nodePath, script, line, from, to}, with to the path that reaches it now. Scripts are left as they were, as the editor leaves them, so each line listed fails until it is changed. It reads $Path, %Unique, and a string handed to get_node, get_node_or_null or has_node. A path built at run time is not seen.

delete answers deletedWithIt, each node of this scene's own that went with it. stillNaming lists each node path and track that named a deleted node, here and in the scenes instancing or inheriting this one. A node-typed value that held one now holds null, marked cleared: true. connectionsRemoved lists each connection from or to a deleted node, as {sourceNodePath, signalName, targetNodePath, methodName}.

delete takes from a scene instancing or inheriting this one what it kept for a deleted node. dropped lists it as {scenePath, nodePath, entry}, entry being values, node, connection or editable. That scene is named under followed.

duplicate answers connectionsCopied, the connections its copy got, in the shape a delete gives. notUnique lists each copy of a node with a unique name, which the original keeps.

change_type answers nodeType and wasType, with scriptClass when nodeType named a class_name. dropped names each value the new class lacks, and connectionsRemoved each connection it has no signal or method for. cleared names each node value typed so it cannot hold the new class, now null, as {nodePath, property}.

save_branch writes the node and its children to newScenePath, .tscn when it has no extension. They keep their values, built-in resources, groups and the connections among them. The instance put in its place keeps the node's name, place among its siblings, position, rotation, scale and unique_id. It answers nodePath, newScenePath and index.

save_branch's connectionsLost lists each connection from inside the new scene to outside it that the file cannot hold. namesOutside lists each node path or node in the new scene that reaches a node outside it, as {nodePath, property, path, names}. A path reaches it only where the scene is instanced as here, and a node is cleared (cleared: true). A %unique path across the branch edge is written as the plain path, under retargeted, and scriptsNaming gives each script line naming a node that way. A scene that instances or inherits this one and keeps values below the branch gets the instance marked editable there, named under followed.

set_tilemap_cells answers placed and erased. They count the cells as they end.

get also answers a GridMap's cells and library items, and a MeshInstance3D's meshFacts: aabb, surfaces and problems. An imported model is a scenePath too.

add_collision shapes the body above the mesh, or a new StaticBody3D under it. bake_csg takes the top CSG shape and keeps it.

bake_navigation answers polygons, vertices and savedTo, the polygon's file. made is true when the region had none and was given one. A note says why when none came out, and meshesNote gives the engine's mesh warning. A 2D bake that read no obstacle says in its note that all its outlines enclose is walkable. It names the nodes giving obstacles that sit under no region.

batch saves once, all edits or none, and a later edit sees earlier ones. set with match answers matched, and notWritten for matches in closed instances.

A node this scene inherits takes values of this scene's own. So does a node inside an instance once that instance's editableChildren is true. editableChildren false answers the nodes whose values went under droppedValues and the added nodes under droppedNodes. unset of a shader parameter is written back at the shader's default by an editor with a renderer on its next save.

run takes code as a function body with scene, the root of the scene loaded from its file and not in a tree, so get_tree() and await do not work. return gives result, a node as its path from the root. The file is written only with save true, and not when the code raised an error or was still looping at timeoutMs. A node the code adds under the root is saved. With an editor serving the project the code runs in the editor, where scripts that are not tools do not run.

## scene_signal

Connects, disconnects and lists signals in a scene file. A connect to a missing method, or one that cannot take the signal's arguments, is written, with methodFound or argumentsFit false. A missing method is refused with binds or unbinds. A write puts back each connection the engine dropped on load, under unmadeConnections.

Can overwrite, remove or end what is there, through `disconnect`.

Every op needs `projectPath` and `scenePath`.

Operations (`op`):

- `connect` (needs `sourceNodePath`, `signalName`, `targetNodePath` and `methodName`, takes `flags`, `binds` and `unbinds`).
- `disconnect` (needs `sourceNodePath`, `signalName`, `targetNodePath` and `methodName`).
- `list` (takes `nodePath`): every connection.

Arguments:

- `scenePath` (string): Such as "scenes/main.tscn".
- `sourceNodePath` (string): Emitter.
- `signalName` (string): Such as "pressed".
- `targetNodePath` (string): Receiver.
- `methodName` (string): Method on the receiver.
- `flags` (number): ConnectFlags summed: deferred 1, persist 2, one_shot 4, reference_counted 8, append_source_object 16.
- `binds` (array): Appended after the signal's arguments. [] removes them. Default unchanged.
- `unbinds` (integer): Signal arguments dropped from the end. 0 removes. Default unchanged.
- `nodePath` (string): Only this node's.

### scene_signal answer

Each connection answers its flags as the number and as flagNames, binds and unbinds only when it has them. persist is on every connection, since a scene saves no other kind, and is added to flags either way. A read can name inherited, 32, on a connection an instanced scene makes. A connect of a pair already connected says alreadyConnected, and keeps what the call does not give. flagsBefore, bindsBefore and unbindsBefore show what it changed. Until a method a connect names exists, the signal fails each time it is emitted. A method may not take what the signal passes, with its unbinds, binds and appended source. Such a connection is written too, and answers argumentsFit false with misfit saying why. list gives each connection its methodFound, and misfit when it has one. It marks editable false on a connection a scene this one instances or inherits makes, and names that scene under madeIn. A file can hold a connection the engine loads the scene without. It binds to a missing method, or its source no longer declares its signal, or its node is gone. Any tool writing the scene, this one included, puts each back as the file held it and names it in its answer under unmadeConnections.

## scene_animation

Reads and edits AnimationPlayer animations and AnimationTree states in a scene file. Add the player or tree with scene_node add. Autoplay is scene_node set.

Can overwrite, remove or end what is there, through `remove_track`, `set`, `rename`, `remove`, `remove_state` and `disconnect_states`.

Every op needs `projectPath` and `scenePath`.

Operations (`op`):

- `read` (needs `playerNodePath`, takes `animationName`): a player's animations, or one with tracks in add_track's shape.
- `read_states` (needs `animTreePath`, takes `stateMachinePath`): a state machine's states and transitions, or a blend tree's or space's parts.
- `create` (needs `playerNodePath` and `animationName`, takes `length`, `loopMode` and `step`): a new animation, and its library when the player lacks it.
- `add_track` (needs `playerNodePath`, `animationName` and `track`, takes `preset` and `replaceKeys`): property or method track.
- `remove_track` (needs `playerNodePath`, `animationName` and `track`, takes `times`): every matching track, or some of its keys, and a track left with no key goes.
- `set` (needs `playerNodePath` and `animationName`, takes `length`, `loopMode` and `step`): length, loop mode or step.
- `rename` (needs `playerNodePath`, `animationName` and `newName`): an animation, with what plays it.
- `remove` (needs `playerNodePath` and `animationName`): an animation, clearing the player's autoplay when it named it.
- `add_state` (needs `animTreePath`, `stateName` and `animationName`, takes `stateMachinePath`): a state playing an animation, written even when the player lacks it.
- `add_blend_node` (needs `animTreePath` and `nodeName`, takes `animationName`, `stateMachinePath` and `nodeType`): a node in a blend tree or state machine.
- `add_blend_point` (needs `animTreePath` and `position`, takes `animationName`, `stateMachinePath`, `nodeName` and `nodeType`): a point in a blend space.
- `connect_blend` (needs `animTreePath`, `fromNode` and `toNode`, takes `stateMachinePath` and `input`): one blend tree node into another or into output.
- `remove_state` (needs `animTreePath` and `stateName`, takes `stateMachinePath`): a state and its transitions.
- `connect_states` (needs `animTreePath`, `fromState` and `toState`, takes `stateMachinePath`, `transitionType`, `advanceCondition` and `advanceMode`).
- `disconnect_states` (needs `animTreePath`, `fromState` and `toState`, takes `stateMachinePath`).

Arguments:

- `scenePath` (string): Such as "scenes/main.tscn".
- `playerNodePath` (string): AnimationPlayer node.
- `animationName` (string): "walk", or "moves/walk" with its library. read: omit to list all.
- `newName` (string): The new name.
- `length` (number): Seconds, above 0. create: default 1.
- `loopMode` (one of none, linear, pingpong): create: default none.
- `step` (number): Snap seconds, 0 or more. create: default 0.1.
- `track` (object): add_track: the track to add. remove_track: the one to remove, as read answers it.
- `times` (array of numbers): Key times to remove. Default every key.
- `preset` (one of fade_in, fade_out, pulse): Property and keyframes of a 2D or Control track, given type and nodePath.
- `replaceKeys` (boolean): Overwrite a key at the same time. Default false refuses.
- `animTreePath` (string): AnimationTree node.
- `stateName` (string): State name.
- `stateMachinePath` (string): Names down to a nested machine, tree or space. Default the root.
- `nodeName` (string): Name of the node. add_blend_point: default after the animation.
- `nodeType` (one of Animation, Blend2, Blend3, Add2, Add3, Sub2, OneShot, TimeScale, TimeSeek, BlendTree, StateMachine, BlendSpace1D, BlendSpace2D): Default Animation.
- `position` (number or object): Number (1D) or {x, y} (2D). The range widens to it.
- `fromNode` (string): Node whose result is fed in.
- `toNode` (string): Node fed. "output" is the tree's result.
- `input` (number or string): Index or name. Default the first free one.
- `fromState` (string): Source state. One from Start sets the first state.
- `toState` (string): Target state.
- `transitionType` (one of immediate, sync, at_end): at_end waits for the animation to end, sync keeps the playback position. Default immediate.
- `advanceCondition` (string): Name under parameters/conditions/. Needs advanceMode auto.
- `advanceMode` (one of auto, enabled, disabled): enabled advances only by travel(). Default auto with advanceCondition or from Start, else enabled.

### scene_animation answer

read and read_states need no editor. add_track on an existing track adds keys to it. remove_track takes out every matching track, or with a method only the keys calling it. read without animationName lists the animations, each with the number of its tracks under tracks. add_track on a path the animation already has a track of that type for answers existingTrack true, and keysAdded beside keys, the track's count. replaceKeys names each key it replaced under keysReplaced, its time and the value it held, and keysAdded then counts only the new times. A key written past the animation's end, by add_track or by a set that shortens it, is kept. pastLength names it, since it never plays. To move a key, remove it with times and add it at the new time. create names a library it made under libraryMade, an empty name being the player's default library. rename renames the player's autoplay and every state playing the animation, named under autoplay and statesFollowed. remove clears the player's autoplay when it named the animation. statesPlayingNothing names the states that played it, which stay until remove_state takes them out. read_states gives each state that plays an animation animationFound, and animationMissing saying why when the player lacks it. add_state writes a state for an animation the player lacks all the same, and answers animationFound false. It puts the state right of the rightmost state in the graph, answered under position. remove_state names the transitions it took out under transitionsRemoved. Every state machine has Start and End, which cannot be added or removed. A transition from Start sets the first state. An immediate auto transition with no advanceCondition leaves its state the frame the state is reached. advanceMode defaults to auto for a transition leaving Start, since a machine leaves Start only through an auto one. read_states also reads a blend tree or space. scene_node set tree_root gives the tree its root. Blend amounts are under parameters/ on the AnimationTree.

## script_edit

Creates GDScript and C# files, adds members, renames a GDScript or C# class or member project-wide, or fixes safe warnings. To change a line, edit the text. Read a rename's leftAlone before calling the rename done. create writes a .uid and puts its class_name in the class list, and an open editor then scans and reloads changed scripts. ok false after a write leaves the files changed. A rename's lists past 300 lines go to a file under .godot.

Can overwrite, remove or end what is there, through `rename` and `fix_warnings`.

Every op needs `projectPath` and `scriptPath`.

Operations (`op`):

- `create` (takes `className`, `extends`, `content` and `template`): a new script file.
- `modify` (needs `modifications`): add members to an existing script.
- `rename` (needs `symbol` and `newName`, takes `newScriptPath` and `preview`): wherever the engine uses it.
- `fix_warnings`: prefix unused locals and parameters with _, then check.

Arguments:

- `scriptPath` (string): In the project, such as "scripts/player.gd".
- `className` (string): Not with content.
- `extends` (string): Default the template's class, else Node. Not with content.
- `content` (string): The whole file as given, instead of template, className and extends.
- `template` (one of singleton, state_machine, component, resource): resource extends Resource, the others Node.
- `modifications` (array of objects): Applied in order.
- `symbol` (string): Declared by scriptPath: its class_name, or a top-level method, variable, constant, signal, enum, enum value or inner class. All but a class_name need the editor open. In .cs, any type or member.
- `newName` (string): Must be unused.
- `newScriptPath` (string): Also moves the script here with its .uid. The paths naming it are rewritten as resource_edit move rewrites them.
- `preview` (boolean): Report what would change and be left alone, writing nothing. Default false.

### script_edit answer

fix_warnings reads the warnings of one .gd script as script_diagnostics does and prefixes with _ each unused variable, local constant and parameter. fixed lists each change with its line, was and now. left names every other warning, and why. The script is checked again, and put back when it no longer compiles.

Each GDScript write is loaded and answered with parses. modify makes every addition or none, and rename writes every file or none.

A .cs scriptPath writes C#, and nothing is compiled: script_diagnostics does that. create writes a partial class named as the file, deriving from extends, and takes the resource template only. modify adds members to that class: params, varType, returnType, values, defaultValue and body are C#. add_variable and add_constant need varType. exportHint takes range(a, b). There is no isOnready.

rename in a .cs file asks Microsoft's C# language server and needs no editor. It renames every use in the .cs files and what scenes and resources save for the member. Renaming the class named as its file takes newScriptPath.

create answers the extends and class_name the engine read (class_name null for a script declaring none). It writes the .uid beside the script and answers it under uid. A class_name is put in the project's class list, and registered says whether it is there. An editor serving the project scans for it (editorRescanned).

create refuses a class_name another script or an engine class holds, or an extends naming no class, with nothing written. parses is false for a script that fails only because a script it depends on does, and dependencies_with_errors names those.

modify refuses additions that would stop a script that parses from parsing, and changes nothing. It gives the engine's reasons and the line each addition is on. With an editor serving the project it reloads the script there too (editorReloaded). editorNote says when it could not, or when a script tab holds unsaved edits that saving would write over the file.

rename renames a class or a member wherever the engine uses it. A class_name is renamed from the files and needs no editor. That covers every bare use in code, the declaration, and the script_class a .tres records. It covers doc links such as [Told] and [method Told.say] too.

rename of anything else, an inner class and an enum value included, works from what the editor's language server resolves to it, so it needs the editor open on this project. A method is renamed together with every override of it in the classes inheriting it. Doc links naming the member through any class inheriting it are renamed too. So is a scene's or resource's saved value of a variable on a node or resource whose script inherits it. So is a connection naming the signal on its emitter or the method on its receiver.

rename refuses a new name already taken, with nothing written. For a member, that includes a new name a class inheriting it already uses in code. changed lists each file with its changed lines as they now read.

leftAlone lists every other whole-word occurrence of the old name with what the tokenizer makes of it. That is code, string, comment, doc, nodePath, scene, text, or ignored for a file under a .gdignore directory. Where it is not plain, it says why. One case is a string that is the old name whole. Others are a node named like the class, and a call on a value whose type the analyser could not tell.

Nothing renames or compiles such a string, such as find_children's type or a call's method name. A comment, documentation line, string or text file line with nothing more to say is under leftAloneInProse by file, kind and line. Code that is certainly another symbol of the same name is under leftAloneOtherSymbols. summary.leftAlone counts each of the three lists beside the total.

Past 300 lines the two grouped lists are written with each line's text to a file under the project's .godot directory. leftAloneDetail names the file. The newest ten such files are kept. Nothing in them was changed.

A member rename answers under languageServer how many requests it made and how long they took. Afterwards an open editor scans the changed files and reloads every changed script, under editor. With no editor the class cache is rebuilt and the changed scripts compiled in a fresh engine, under classCache and compiled.

written is true once the files are written. ok is false when what came after the write failed. The files are then left changed, and note says so.

newScriptPath also rewrites every string that names the moved script by path, in the style it was written (res:// or relative). It rewrites the relative paths in the moved script itself too. A relative string stays as written where resource_edit move leaves one.

## script_info

Reads a .gd or .cs file. To find a word, project_search.

Changes nothing.

Every op needs `projectPath` and `scriptPath`.

Operations (`op`):

- `structure` (default, takes `includeInherited`): members, class_name, extends and dependencies, from the file.
- `symbols`: language server symbols with kind and lines.
- `completion` (needs `line` and `character`): completions at a position, at most 100.
- `hover` (needs `line` and `character`): hover text at a position.
- `definition` (needs `line` and `character`): where the name at a position is declared.
- `references` (needs `line` and `character`): every use of the name at a position.

Arguments:

- `scriptPath` (string): In the project, such as "scripts/player.gd".
- `includeInherited` (boolean): Also members inherited from project scripts. For a native base class, editor_classes info.
- `line` (integer): From 1, as the editor shows it.
- `character` (integer): Column from 1, a tab counts as one.

### script_info answer

structure of a .cs file is read from its text, with no engine or .NET. It answers language C#, class_name and extends of the class named as the file, is_abstract and global_class. Then signals, variables (fields and properties, is_export for [Export]), functions, constants, enums, inner_classes and line_count, each with its line. The other ops on a .cs file ask Microsoft's C# language server, installed with dotnet tool install --global roslyn-language-server --prerelease. It needs a .csproj and no editor, and the first call loads the project. definition and references give each place's file, line, column and text. structure gives each parameter's default as the source text after its =, so = null reads "null". A parameter with none gives null. Static variables are marked is_static. A variable written with := has the type of a literal or built-in constructor it is given, marked inferred, as a constant always does. An export in an inspector group names it under group, as "Stats/Loot" for a subgroup. Each enum has its members under values and their numbers under numbers, counted as the engine counts and left out from one given an expression. inner_classes gives each with its name, line and extends, and its own members in the same fields. It also answers class_name, extends, is_abstract and line_count. dependencies are the paths the script loads or preloads as written, by a constant too, and the paths it or an inner class extends by. Then come the scripts declaring each project class_name its code uses, which classes_used names with the class. autoloads_used names each autoload the code uses, with its script. A member or inner class with a ## comment directly above it carries the text as doc. The script's own comment above class_name or extends comes back as class_doc. With includeInherited each inherited member carries inherited_from, the file declaring it. The answer gains inherits_from, the chain walked, and a name the script overrides is listed at both its lines. symbols gives each symbol its kind, the line and column of its name, and lastLine, the end of its declaration. detail is the language server's own text, which writes a default through the engine (Callable() as "null::null") and leaves out a signal's argument types. completion is narrowed to the part of a name written before the position. symbols, completion and hover name under unseenByEditor each project class the editor cannot see yet, with unseenNote. The language server reads such a class as nothing. A completion after self. in a script extending one comes back empty. editor_rescan brings it in.

## script_diagnostics

Checks scripts for errors and warnings with the editor's language server. Use after every script edit. With no editor, a headless engine compiles and checkedBy says engine. C# is checked by dotnet build. Lines and columns count from 1. content checks text not yet written. If staleAnalysis appears, run editor_rescan.

Changes nothing.

The call needs `projectPath` and `scriptPath`.

Arguments:

- `scriptPath` (string or array of strings): Script, folder (all .gd and .cs below) or a list, such as ["scripts/economy", "ui/shop.gd"].
- `content` (string): Text to check instead of the file: one .gd or .gdshader scriptPath.

### script_diagnostics answer

With content, a headless engine compiles that text as the .gd or .gdshader at scriptPath, which need not exist, and writes nothing to it. Errors and warnings come with lines and no columns. A .cs script is checked by dotnet build on the .csproj beside project.godot, which needs the .NET SDK and no engine. Its diagnostics carry severity, code, message, line and column. errorsElsewhere lists the errors the build found outside the scripts asked for, each with its file. A folder takes in .cs files where the project has a .csproj. Each diagnostic carries its severity, its message, and line, column, endLine and endColumn as the editor shows them. One script is answered on its own. Several are answered together, each named by its res:// path. A script with nothing to report is named in nothingReported. Every other is answered under scripts, and a script that could not be read is named with why. A folder skips what the engine skips and the addons gdharness installed. A script named under a folder holding a .gdignore is checked as asked and listed under underGdignore. One under a folder holding its own project.godot is listed under inNestedProject. A class the class cache lacks is put in it first, under classesRebuiltFirst. The engine, with no editor, answers every error up to the first syntax error, at its line with no column. It answers the warnings at the levels the project sets, and warnings is null when it could not. A method or property another class lacks is not a compile error, since the object may be a subclass that has it. dependenciesWithErrors names the other scripts that failed while it loaded. typesMissingFromTheClassCache names a project class the engine could not resolve because the cache lacks it. A language server that stops answering partway leaves the rest to the engine. checkedBy then says language server, then engine, and checkedByLanguageServer counts the scripts it answered. A diagnostic the files disprove is named rather than passed on. A member the class cache or a project class it extends declares comes back under contradictedByTheFile, with the declaring script. A project class the diagnostic could not resolve comes back under typesTheEditorHasNotLoaded, with inTheClassCache. staleAnalysis names the remedy, usually editor_rescan. For an enum member, constant or static function of a global class, the remedy is editor_rescan with reloadScript on the declaring script. After a scan that left the class cache shorter than the files, the remedy is editor_launch restart. A class missing from the cache is mended by project_import refresh_classes.

## resource_edit

Reads, creates and changes resources, and works on project files. repair mends paths broken by a move made outside gdharness. create makes a .tres of any resource class (a Material class for a material). read answers in modify's form. Theme items are properties like `Button/colors/font_color`. A modify drops the lines read lists under notLoaded. move with no editor writes .uid and .import files, and leaves paths in .scn and .res files (leftAlone). A relative path stays as written in text, tooltip_text, placeholder_text, resource_name, node names, groups, ; comment lines and .import files. A GDScript comment stays whole.

Can overwrite, remove or end what is there, through every op but `read`, `copy` and `history`.

Every op needs `projectPath`.

Operations (`op`):

- `repair` (takes `write`): mend broken references.
- `read` (needs `resourcePath`, takes `includeDefaults`): the properties a file sets.
- `create` (needs `resourcePath`, and `resourceType`, or `preset`, takes `properties` and `script`).
- `modify` (needs `resourcePath`, takes `properties` and `unset`): set or unset properties.
- `create_shader` (needs `resourcePath` and `shaderType`, takes `code`): a .gdshader file.
- `create_tileset` (needs `resourcePath` and `sources`): a TileSet from atlases, then modify writes layers and tile data.
- `create_mesh_library` (needs `resourcePath` and `scenePath`): a MeshLibrary for GridMap, from a scene of meshes.
- `set_theme_color` (needs `resourcePath`, `controlType`, `colorName` and `color`): Theme colour.
- `set_theme_font_size` (needs `resourcePath`, `controlType`, `fontSizeName` and `size`): Theme font size.
- `remove_theme_item` (needs `resourcePath` and `controlType`, takes `item`): one item or a whole type.
- `move` (needs `resourcePath` and `newPath`, takes `preview`): file or directory, rewriting paths naming it.
- `copy` (needs `resourcePath` and `newPath`): file or directory, its copies naming each other.
- `delete` (needs `resourcePath`, takes `force`): file or directory, refused while referred to.
- `replace` (needs `resourcePath`, `query` and `replacement`, takes `regex`, `caseSensitive`, `fileTypes` and `write`): text in every file under resourcePath, previewed unless write.
- `history` (takes `resourcePath` and `id`): what calls changed, or how id differs now.
- `restore` (needs `id`, takes `resourcePath` and `overwrite`): files as before change id.
- `write_text` (needs `resourcePath` and `content`, takes `overwrite`): a .json, .md, .cfg or other text file.

Arguments:

- `resourcePath` (string): In the project, such as "sprites/hero.png". move, copy, delete: also a directory. replace: the folder or file, "res://" for all. history, restore: only what is under it. read: also a sub-resource, such as "res://hero.tscn::Animation_jump".
- `resourceType` (string): Such as "PhysicsMaterial", or a class_name.
- `properties` (object): Godot names, values as in scene_node properties.
- `unset` (array of strings): Removes these, such as "shader_parameter/tint". An editor's next save writes an unset shader parameter back.
- `script` (string): Script to attach.
- `preset` (one of metal, glass, glow, flash, outline): A ready-made 3D material, or a 2D ShaderMaterial (flash, outline). properties win over it.
- `includeDefaults` (boolean): Include default values. Default false.
- `shaderType` (one of canvas_item, spatial, particles, sky, fog): The shader_type.
- `code` (string): Default a minimal shader of that type.
- `sources` (array of objects): One per texture. A resourcePath that already exists is refused.
- `scenePath` (string): Each child of its root is an item.
- `newPath` (string): In the project. .import and .uid go along.
- `force` (boolean): Although still referred to.
- `query` (string): Matched within one line.
- `replacement` (string): With regex, $1 is a group.
- `regex` (boolean): Default false.
- `caseSensitive` (boolean): Default false.
- `fileTypes` (array of strings): Default every text file.
- `write` (boolean): Default false: preview.
- `content` (string): The whole file.
- `overwrite` (boolean): Default false.
- `id` (string): A change history lists.
- `preview` (boolean): Report what would move and change, writing nothing. Default false.
- `controlType` (string): A Control or Window class such as "Button", or a type variation. A name that is no class is set as a variation.
- `colorName` (string): Such as "font_color".
- `color` (object or string): r, g, b (and optional a) from 0 to 1, or "#ff8000".
- `fontSizeName` (string): Such as "font_size".
- `size` (number): Whole pixels, 1 or more.
- `item` (string): Such as `colors/font_color`. Without it, every item of controlType goes, with its base_type when it is a variation.

### resource_edit answer

create and modify answer each property given under properties as the file holds it once saved. modify answers each one unset under unset. A property given its default is left out of a .tres file and named under notStored. alsoChanged names what the engine changed in step with a given property. alsoSaved names what the save changed, added or dropped in the main resource, as {property, was, saved}.

create and modify name under loadsAs and setByScript (with setByScriptNote) what a script of the resource changes as the file loads. When a headless engine writes a resource whose script is not a tool, what that script changes is put back before the save. One where that cannot be done is refused with the file left as it was.

A resource built into a scene becomes a file of its own in two calls. First create it with its _type and the rest of what a read answers for it as properties. Then set the property to the new file.

read lists under notLoaded the lines the engine does not load, which a modify drops. read of a shader says whether it compiles under compiles, with compileErrors. A Curve reads as the inspector shows it (point_count, point_0/position). A file never imported is refused with the reimport that imports it.

create_tileset gives a wholly transparent cell no tile and lists it under leftBlank. It describes a strip no whole tile reaches under notInAnyTile. It answers tileSize, the size the first source sets. A custom data layer written with modify after it takes a type name such as "int". create_shader answers compiles, and compileErrors with each error's line. create_mesh_library takes shapes and navigation below each child, and names under skipped those with no mesh.

set_theme_color and set_theme_font_size set a controlType that is no Control or Window class as a type variation, with a note saying so. A colorName or fontSizeName the engine's theme gives the class none by is set, and its note names the nearest one the theme has. remove_theme_item without item takes the type with every item, and its base_type when it is a variation. The answer names each one removed.

move rewrites every path naming what moved in a scene, resource, script, project.godot or other text file. It keeps the style each was written in, res:// or relative. It rewrites the relative paths inside a moved file too. leftAlone answers what this cannot rewrite: a .scn or .res file, and a string naming it any other way, such as the start of a path built at run time. A preview is refused when the move would be.

move leaves a relative string as written in the text, tooltip_text, placeholder_text and resource_name of a scene or resource. So does one in node names and groups, on a ; comment line and in a .import file. A GDScript comment stays whole.

history lists each call that changed files, newest first. With id it answers each file's diff from the copy kept before the call to the file now, and changedSince. A file written but not named in the call's arguments can have earlierContent not kept. Git holds committed files: this also covers a project without it, untracked and ignored files, and uncommitted work.

delete names each file still referring to what goes, with its lines, and deletes nothing unless force. .uid and .import go with a file. copy gives the copy uids of its own, points what the copied files say of each other at the copies, and drops a copied class_name, listed under classNamesDropped. replace answers each changed line as was and now, at most 100. It is a preview unless write is true.

repair takes each reference to a file that is not there, or that a uid finds elsewhere, and names the file it means under repairs, with proof uid or name. name is the one file of that name and type in the project. It never picks between two: unrepaired lists the rest with their candidates and why. It shows the lines it would change, and writes them only with write: true. notRewritten names a referring file it found nothing to change in, such as a path built in code.

move with an editor open brings it up to date as after a move in the FileSystem dock. With none, an import pass rebuilds the uid cache. uidTable says whether it ran, and writtenByImport names the .uid and .import files it gave. A directory's answer names each file moved.

## editor_launch

Opens, restarts or closes a project's editor, and works with its selection, scene tabs, script editor and main screen without raising its window. Most tools need none. open and close save project.godot, dropping keys set to their default. close and restart save the open scenes. Restarting an editor this server opened quits and relaunches it, so ending this server between them, as a reconnect does, leaves no editor. close also ends an unconnected editor this server opened. Games a visible editor plays open a window.

Can overwrite, remove or end what is there, through `restart`, `close`, `rebind` and `close_scene`.

Operations (`op`):

- `open` (default, needs `projectPath`, takes `hidden`, `draws` and `silent`): answers before it connects.
- `restart` (takes `hidden`, `draws` and `silent`): restart and wait, applying a gdharness upgrade.
- `close`: quit and wait.
- `rebind`: end the connected editor's debug sessions and restart its debug adapter.
- `selection` (needs `projectPath`): selected nodes and files.
- `select` (needs `projectPath` and `nodePaths`, takes `scenePath`): select nodes, opening scenePath first if given.
- `scenes` (needs `projectPath`): open scene tabs.
- `open_scene` (needs `projectPath` and `scenePath`): open a scene, or switch to its tab.
- `close_scene` (needs `projectPath`, takes `scenePath` and `discardUnsaved`): close a scene's tab.
- `script` (needs `projectPath`): the script shown and the cursor.
- `open_script` (needs `projectPath` and `scriptPath`, takes `line` and `column`): show a script, at a line.
- `message` (needs `projectPath` and `message`, takes `severity`): show a short message in the editor.
- `main_screen` (needs `projectPath` and `screen`): switch the main screen.

Arguments:

- `scenePath` (string): Such as "scenes/main.tscn".
- `nodePaths` (array of strings): From the scene root, which is ".".
- `discardUnsaved` (boolean): Close a scene with unsaved changes and lose them. Default false.
- `scriptPath` (string): In the project, such as "scripts/player.gd".
- `line` (integer): Counted from 1.
- `column` (integer): With line. Default 1.
- `message` (string): The text to show.
- `severity` (one of info, warning, error): Default info.
- `screen` (one of 2D, 3D, Script, Game, AssetLib): The view to switch to.
- `hidden` (boolean): Out of sight. Default false, on restart as it was. Quits after 10 idle minutes. gdharness/editor/idle_close_minutes changes that, 0 disables.
- `draws` (boolean): Renderer for editor_capture when hidden, on Windows. Default false, on restart as it was.
- `silent` (boolean): No sound. Default true, on restart as it was.

### editor_launch answer

close answers settingsDropped, what its save took out of project.godot. It is left out when the save took nothing. settingsNote says when the file could not be read to tell. An editor stopped before it connected is answered with beforeConnecting.

close and restart name under savedScenes the open scenes that had unsaved changes and were saved on the way out. The list is empty when none had. A scene that would not save refuses the close or restart and leaves the editor running. Both answer tookMs, how long the editor took to go or to come back.

restart answers with the version that came back, and hidden, whether it came back with no window. Since it waits for the editor to return, it also says under settingsDropped which keys its save dropped. An open answers as soon as the process exists, and the save happens during the import minutes later. editor_status carries that reading once the editor has connected. Nothing else will say a key went until something depends on one.

restart answers lspListening and dapListening once the editor's servers are up. When either came back without its port, serversSaid gives the lines the editor's log panel has about its servers. That is the one place Godot says why a port would not bind. When it was the debug adapter, the editor that came back binds it again, and debugAdapterRebound says whether that took.

rebind ends the debug adapter's sessions and answers rebound, with lspListening and dapListening. Its serversSaid holds the lines that rebind made the panel print.

A restart that a server's end interrupted shows as restartInterrupted in editor_status. The open that finishes it says so under finishesRestart. An editor a server opened is started again by the server as it was started, once the old one has gone. It waits 90 seconds for that, or GDHARNESS_EDITOR_RESTART_TIMEOUT_MS. One opened by hand restarts itself and comes back with a window, so one with no window is refused unless hidden: false accepts one.

open starts an ordinary visible editor on the desktop in use, shown on Windows without being activated. hidden: true opens it out of sight and headless, with its servers as usual. On Windows it sits on a desktop of its own, where the games it plays open too.

selection answers the current scene's scenePath, the selected nodes with nodePath from its root and type, and the files selected in the FileSystem dock. select replaces the node selection, and an empty list clears it. scenes lists the tabs with current and unsaved, a scene never saved having an empty scenePath. close_scene closes the current tab unless scenePath names another, and leaves the current one in front. script answers scriptPath, line, column (from 1), lineText, selectedText, unsaved and openScripts, with an empty scriptPath when the script editor shows none. open_script answers the same. message shows a toast in the editor's corner and takes no focus. main_screen switches between the views named along the top of the editor.

A game a visible editor plays opens as a window on the desktop in use. open refuses while an editor of the project is already running and has not reached this server, and names its pid. It refuses when the editor it would start could never reach this server. That is a folder that is neither the project this server serves nor a git worktree of it, or one without the gdharness editor addon installed and enabled. It is also a project whose editor a restart is already bringing back, or one whose editor addon on disk is another release's.

## editor_run

Runs the project or a scene. Output is in editor_output. A scene that prints an answer and quits is start, then wait. start says under runtime whether runtime_* can reach the game. A start ends the run of its project and user:// folder, and goes beside any other. start and check first import what changed on disk since its import. Without the addon, start adds the runtime to the running game, writing no project file.

Can overwrite, remove or end what is there, through `stop`.

Operations (`op`):

- `start` (default, needs `projectPath`, takes `scene`, `suites`, `args`, `engineArgs`, `headless`, `visible`, `silent`, `executable`, `godot`, `savesIn`, `env`, `network`, `runtimeWaitMs`, `stopOnError`, `profile`, `engineCalls` and `graceful`): run until it quits or is stopped.
- `stop` (takes `andChildren`, `graceful` and `pid`): end it and answer errors and warnings.
- `check` (needs `projectPath`, takes `scene`, `args`, `engineArgs`, `godot`, `savesIn`, `env`, `frames` and `timeoutMs`): boot headless for a few frames and report whether it booted clean.
- `save_damage` (needs `projectPath` and `file`, takes `scene`, `args`, `env`, `frames`, `timeoutMs` and `older`): boot on damaged copies of a save.
- `wait` (takes `timeoutMs` and `pid`): until it ends, stops in the debugger or crashes, then answers like editor_output.
- `explore` (needs `projectPath`, takes `scene`, `frames`, `seed`, `runs`, `shrinkRuns`, `shrinkMs` and `timeoutMs`): random input in headless games, saving what breaks.
- `profile` (takes `callersOf`, `mark`, `since`, `limit` and `pid`): time per GDScript function.

Arguments:

- `scene` (string): Instead of the main scene. A script is no scene: put it on a scene's root.
- `suites` (string or array of strings): gdUnit4 suite file, directory or list to play instead of a scene. Needs gdUnit4 and this release's tests addon in the project.
- `args` (array of strings): Game arguments, such as ["--level=2"].
- `engineArgs` (array of strings): Such as ["--max-fps", "60"]. --fixed-fps lets a headless game run faster than the clock.
- `headless` (boolean): true runs with no window, false forces one. Default a window if there is a display.
- `visible` (boolean): Show the window on your desktop. By default on Windows it goes on a desktop of its own, with --disable-vsync and --max-fps 60. On Linux and macOS the window shows either way.
- `silent` (boolean): Default true: this server starts a windowed game muted. false lets a connected editor play it (it plays headless only if main_run_args hold --headless). args, engineArgs, env, savesIn, godot or executable make this server start it either way. debug_* cannot reach an executable.
- `executable` (string): An exported build to run, in the project or absolute. No scene or profile.
- `godot` (string): Absolute path to another Godot.
- `savesIn` (string): Absolute directory for user://, whose path runtime.userDir answers. macOS ignores it, so the run writes the player's own saves.
- `env` (object): String map.
- `network` (object): Relay to a host game on this PC, adding delay and loss. args or env name its port as {relayPort}.
- `runtimeWaitMs` (integer): Wait for the runtime to announce. Default 1.5x the slowest of the scene's last five boots, 5000 to 60000. 0 does not wait.
- `frames` (integer): check, save_damage: default 3. explore: physics frames each game plays, default 1800.
- `seed` (integer): The same seed on the same build sends the same input. Default 1.
- `runs` (integer): Games to play, on seed, seed+1 and so on. Default 1.
- `shrinkRuns` (integer): Reruns to cut the steps to a fault down, per fault. Default 20; 0 keeps them all.
- `shrinkMs` (integer): Time to start those reruns in, per fault. Default 45000.
- `timeoutMs` (integer): check, save_damage: per boot and slot wait, default 60000. wait: 600000. explore: hang limit per game, default 120000.
- `file` (string): Such as user://save.dat.
- `older` (string): An old version's save to try too, absolute or user://.
- `stopOnError` (boolean): Stop at the first script error. Default false.
- `profile` (boolean): Profile from the start, for op profile. Needs a debug engine.
- `engineCalls` (boolean): With profile: time engine calls too. Crashes a threaded game.
- `callersOf` (string): Also answer where scripts name this function (name or Class.name).
- `mark` (boolean): Mark these totals for a later since "mark".
- `since` (one of mark): Only what ran after the mark.
- `limit` (integer): Most self time first. Default 30.
- `andChildren` (boolean): Also end its own child processes.
- `graceful` (boolean): Ask to close first. Default true. false ends it at once.
- `pid` (integer): This server's game, by pid. stop also takes an unkept game of this project, as editor_status lists under runtimes.

### editor_run answer

start answers through, gdharness for a game this server started itself and editor for one the editor plays. scene is the scene the game started in, the project's main scene when none was given. runtime says whether the game is listening and on which port. When it is not, mayYetAnnounce says whether that is final. false is a runtime that is not coming, and true a game still on its way up, which editor_status will see and runtimeWaitMs waits longer for.

start ends a game whose engine could not create a renderer on the hidden desktop, with mayYetAnnounce false and a note naming the failure. runtime carries addonIsStale and staleNote when the game announced on a runtime addon other than this server's. No runtime_* call is then sent to it, and staleNote says what brings it into step. refreshedClasses names the class_name declarations on disk that the engine's class cache was missing, added before the game started. transcript is the file both the run's streams are written to, so a watch on it can be armed off the start.

A call about a run names it by pid, or by projectPath when one run of that folder goes, and is refused while several go. This server starts the game itself unless a connected editor plays it, as silent says. Its debugger is then the keeper holding it, and the debug_* tools answer for it all the same. args put after the separator, so a flag the engine reads goes to the game instead, and argsNote says so.

The editor plays a game headless only when the project's editor/run/main_run_args holds --headless. So this server starts a headless run of a project whose editor plays with a window. A game that restarts itself with OS.set_restart_on_exit stays one run. editor_output and editor_status follow the process it restarted into, and name those before it under restartedFrom.

importedFirst names the files imported before the run because their import was behind, and uidsWrittenFirst the scripts given a .uid. importTookMs is outside the run's time limit. An exported build carries its own imports and is not asked. A silent windowed run has --audio-driver Dummy in its arguments.

A windowed run this server starts on the hidden desktop has no display to wait on, so it is given --disable-vsync and --max-fps 60. engineArgs, the project's editor/run/main_run_args or its application/run/max_fps can cap its frames instead. A game that turns vsync on as it runs slows to two frames a second again. A headless run with --fixed-fps runs faster than the clock, and its start says so under framesNote. --accessibility always has the game build the tree runtime_inspect accessibility reads.

--write-movie takes an absolute path outside the project ending in .avi or .png, and a run with headless: false. Its directory must exist, with nothing it would write already there. It records at the project's editor/movie_writer/fps unless --fixed-fps says otherwise. Its frames take the project's viewport size, or its display/window/size/window_width_override and window_height_override when the stretch mode is not viewport. --resolution sizes the window and not the movie. A check given --verbose answers with everything printed rather than only errors and warnings.

network is for two games on this PC: start the host, then the client with a savesIn of its own, since a start ends the run of its project and user:// folder. The client connects to 127.0.0.1 on the port written where {relayPort} stands. The relay listens on 127.0.0.1 only and goes when the client's run or this server ends. start, editor_output, wait and stop answer network: relayPort, listening, and toHost and toClient, each counting passed, held (still waiting) and dropped. Over tcp nothing is dropped: a loss holds a chunk back a resend's time, at least 200ms, counted under resent, and refusedByHost counts connections the host's port refused. A toHost that passes with nothing toClient means the host is not answering. WebRTC and Steam are not relayed.

savesIn need not exist. The engine makes Godot/app_userdata/<project> under it, and runtime.userDir names the directory user:// is. On macOS the engine ignores it, and savesNote says so.

stop answers endedPid, for a run the editor plays the pid its game announced under, read at the stop. A pid can be reused, so it can equal the previous game's. exitedBeforeStop is true when the run was already over when the stop came, so nothing was ended. exitCode is then the one it ended with, when anything collected it.

stop answers stopped false in two cases. With the pid under notSignalled, the pid no longer answered as the process the run was started as, so nothing was signalled. The note names the property it failed on. With the pid under stillGoing, what was told to end was still running ten seconds later.

endedThrough says how the stop ended a run that was going:

- close: the game was asked to close and exited, so exitCode is its own.
- keeper: the process that started the game ended it through the handle it holds.
- signal: its pid was signalled once shown to still be the run.
- editor: the editor playing it was asked.

A start that ends the run before it says how under endedPreviousRunThrough, with the same values. One that refused to signal that run names the property it failed on under previousRunLeftBecause. notClosedBecause (previousRunNotClosedBecause on a start) says why a graceful close did not end the game. It has no runtime listening, refuses the close, does not answer it within ten seconds, as a game held at a breakpoint does not, or does not exit within ten seconds after. GDHARNESS_CLOSE_WAIT_MS sets another ten seconds for both.

andChildren ends processes announced as games of this project, or this project's engine run with --path on it, and identifiedBy says which. Any other process under the run is left and named under childrenLeft. childrenUnknown is true when nothing could be listed. A pid is ended only when it announced itself for this project, and the operating system describes it as this project's engine run. That is --path on the project and no editor flag, started before it announced.

check answers hung for a run killed at timeoutMs. errors and warnings count what it printed, which comes back under entries with repeats folded together. printed holds the ordinary lines the run printed, the newest 50 kept, and printedLinesNotShown counts those left out. arguments is the engine command line the check ran, and durationMs runs from that engine's start to the check's answer. A check keeps no run for editor_output to read afterwards, so editor_run start then editor_output reads everything.

check calls an engine crash an error whatever it prints after. The crash handler's report is the entry, and the engine version and the native and GDScript backtraces are its detail. So a crashed run is never booted or clean. A crash that printed no report is an error entry, read off its exit code or signal.

save_damage boots headless once per case, each on a fresh copy of the user:// folder, so the player's own saves are only read. cases has intact, the save as it is, then truncated (the first half), empty, flipped (up to eight bytes inverted) and older when given. outcome is hung (killed at timeoutMs), crashed (a non-zero exit or a signal), errors (it printed some, under entries) or started. Read a case against intact. A save read later than the first frames needs more frames.

start and check wait first for a scan the open editor is running, and for the class cache it writes just after, since a game booted in between resolves no global class. waitedForEditorScanMs and scanNote say how long, and when a scan ran past thirty seconds. They are left out when no scan was waited for.

explore plays each game headless, with a user:// of its own, clicking buttons on screen, pressing the game's actions and common keys, and clicking anywhere. It looks for a script or engine error, a crash, a hang and a tree left paused through 600 frames. found has each distinct fault once, with the seed, the times it happened and the file under res://playtests holding the steps that led there, which gdharness playtest reruns. quitEarly counts games that quit cleanly before their frames were up, which is no fault. It needs the runtime addon.

profile answers a row per function with its script and the function (Class.name when the script declares a class_name). Each row has the line its body's first statement is on, and for a lambda the named function it is written in (within). It has calls, and self and total milliseconds. A property's get and set blocks are named Class.@name_getter and Class.@name_setter, and their rows carry property.

profile adds functionsCounted, scriptMs (the self time of them all) and coveredMs. The functions of gdharness's own runtime are not among them. Their self time is runtimeAddonMs, over runtimeAddonFunctions functions.

complete is true when the engine's own totals arrived, which it sends only when the profiler is switched off. The runtime addon does that as a game quits, so a scene that does its work in _ready and quits is covered whole. Otherwise the answer is the frames summed so far and the note says what that misses.

frames counts the frames of the profile that arrived. The engine's totals also hold the work after the last of them, so once complete a function run every frame can show a call more than frames. firstFrame and lastFrame are the game's own numbers, counted from 0, in a run this server started. A firstFrame above 0 is frames run before the profiler came on, and a gap between the two is frames that never arrived.

Self time leaves out calls to other script functions. With engineCalls: true it also leaves out calls through an engine method, such as callv, emit_signal or any Node method, which are the caller's engineMs, absent when 0. Calls to built-in types and utility functions such as print stay in self time. selfIncludesSuper marks a row that also counts a super call, which the overridden function's row counts again. overheadMs marks a row with at least half its selfMs spent on the profiler's own timing, with perCallOverheadUs measured each run.

The times are wall time summed over every thread, so scriptMs can exceed coveredMs. Compare two profiles taken under the same load. A game the editor plays that was not started with profile: true says it was profiled from the moment it was asked. A run this server started without profile: true is refused, since its debugger is fixed as it starts.

engineCalls crashes the game or corrupts strings when any script runs off the main thread. That is through WorkerThreadPool, a Thread, a node processing on a sub-thread or threaded loading. On Linux and macOS it does so too when a script frees an object through an untyped call. profile alone is safe.

callersOf lists under callers each place, forty at most, with its script, line and the named function it is written in (within). called says whether the function is called there or passed on as a Callable. Each place has the profile's calls, self and total milliseconds for the function it is in. A function called through a string, and a parameter, local or class variable of the same name, are not listed. A property's blocks are asked about by their profile name or by the property's, and each place then says whether it writes the property (access write) or reads it (access read).

A profile with mark answers marked: true, and one with since answers since: "mark" and markSetMsAgo. The mark is kept beside the run's profile, so a server that replaces this one reads it too. Setting it again moves it, and since counts from the mark before it moves. lessThanAtMark counts the functions left out for reading less than at the mark.

## editor_output

Reads game or editor output, each entry with a severity. run also answers counts and clean (no error reported). clean is absent when the console was lost, or when a game the editor played left no runtime report (errorsUnread true). A quit run answers until the next starts.

Changes nothing.

Every op takes `severity`, `contains` and `limit`.

Operations (`op`):

- `run` (default, takes `pid`, `sinceLastCall` and `cpu`): the editor_run game's output.
- `editor` (takes `before`): the editor's own, from its first line.

Arguments:

- `pid` (number): This server's game, by pid.
- `severity` (one of error, warning, info): Lowest severity. Default info: all.
- `sinceLastCall` (boolean): Only entries not yet answered at this severity. Default false.
- `cpu` (boolean): Also cpuSeconds, the processor time used. Costs a subprocess.
- `contains` (string): Only entries with this text, searched in everything printed.
- `limit` (integer): Newest kept. Identical entries merge, counted in times. Default 200.
- `before` (integer): Lines above a repeated group. Default 3.

### editor_output answer

For a run the editor plays the reports come from the game itself, through the runtime addon. A played game without the runtime addon answers with its prints alone, with errorsUnread true and no clean. A run ended by a signal has no exit code, and exitSignal names the signal. endedBy says whether gdharness ended the run. A transcript that has stopped growing is a run between prints rather than a run that is over. startedAt is when the run began and elapsedMs how long it has been going. For a run that is over, endedAt is when it ended and elapsedMs how long it ran. Both are left out when nobody saw the end. running is asked of the operating system whenever there is a process to ask about. For an editor-played run that never announced, running is the editor's answer, which can lag.

An entry with lines under its headline has them as detail. When one of them names a project script, script, line and function say where. That is the at: line when it names one, otherwise the innermost frame of the backtrace that does. A push_error or push_warning has the engine's own push_error as its at: line, so its script and line are the game's call that raised it. Each entry's source says where it was read. transcript is a line of the run's transcript file, which holds both its streams and is how every run with one is read. stdout or stderr is a line of that stream of a run with no transcript. An example is an editor-played run picked up after a reconnect whose first server left no note. debugger is what the editor's debug adapter reported and the game never printed, such as the script error a game stopped on. A printerr line is info: it prints to stderr, and the engine reports no error for it.

op editor answers counts with no clean, since an editor neither passes nor fails. It answers the entries in the order they were printed. Beside them, repeated gives each message shape several lines share. Each shape has how many, what varied in each slot of it and how many different values stood there. It also has the first occurrence, and the ordinary lines above the group. It covers the whole session from the editor's first line, because an editor gdharness opened is asked for a log file as it starts. An editor somebody opened by hand has no console here and is refused. With no editor connected, connected is false. editorRunning says whether the editor whose console it is still runs. editorNote says whether this server closed it, or it went without a close, as a crash does. The next editor gdharness opens on the project starts a new console. With none connected and none ever opened here on the project, there is no console, and the refusal says so. Op editor leaves out the "Path to node is invalid" error Godot prints when gdharness loads a scene holding a ViewportTexture. The same error from a project's own script stays.

## editor_status

Says whether the editor addon is connected, which Godot answers, whether it is playing, and which games with the runtime addon are reachable on this machine. connected false with mayYetConnect true can mean not reached yet.

Changes nothing.

### editor_status answer

When connected is false, mayYetConnect false is an editor that is not there, and true one that may yet dial in. editorCannotConnect is a project without the gdharness editor addon installed or enabled, and its remedies say how to fix that. restartInterrupted means an earlier server quit the editor and never relaunched it, and editor_launch open finishes it. restartUnderway is a restart in progress, so open no other editor.

closedHere says this server closed the editor, and quitUnused that a hidden editor quit after its idle minutes. Each comes with the scenes the next call reopens. awaitingLaunchedEditor names the pid of an editor this server opened that has not connected yet. editorsNotYetConnected names any other editor of the project running and not yet connected.

greeting is an editor that has connected and not yet said who it is, and other calls wait up to ten seconds for it. settingsDropped appears once when the editor this server opened took a key out of project.godot as it saved. identifying is an engine that loaded the editor addon still being told apart from the editor. turnedAway is the last one-job run, such as an import or an export, that was not taken as the editor.

serverVersion is this server's gdharness version, and server names its pid. projectIs, when present, is the version of the project's addons, which differs from this server's (project_info says which to move). configIs is the version the project's MCP config starts.

runtimeConnected counts the games of this server's project on this release's runtime addon. runtimes lists every game on the machine, with ofThisProject saying which are this project's, since another project's game is reached only by naming its projectPath. Each has userDir, the directory its user:// is. A game held at a breakpoint is listed as unreachable. A game the editor played names the editor under editorPid, and so does whatever that game started.

Each game names the runtime addon it loaded under addonVersion, null when it cannot say. addonIsStale is true when that code is not what this server ships. staleNote says what brings it into step: the gdharness upgrade command for the project, a restart for the game, or a reconnect for this server. A second checkout, such as a git worktree, has addons of its own. A runtime_* call to a stale game is refused with the staleNote.

A game speaking a protocol this server does not is listed under unreadable, with which half is older. No tool reaches it until the halves match.

play.play counts the plays the editor has started since it opened, whoever started them, and play.editorPid is the editor. Two reads with different pairs are two plays even when both say playing. game.run names the run editor_output and editor_run stop answer for, with its pid and its project. adopted is true when this server took it over from another server.

game.run stays named after the run ends, beside processActive false, and is null when there is no run. With several runs going it is null and game.runs lists each, with its pid, which the calls about a run take. startedAt and endedAt say when it began and ended. heldAt says whether the run is held, as editor_output says it.

editor.lspListening and editor.dapListening say whether anything accepts connections on lspPort and dapPort, once an editor has connected. A false comes with serversNote. editor_launch rebind binds the debug adapter again, and editor_launch restart the language server.

editor.scan says whether the editor is scanning or importing, and how long ago its last scan finished (finishedMsAgo). It is null when the editor did not answer. editor.openScenes lists the scenes open in its tabs, and editor.editedScene the one it shows. editor.unsavedScenes lists those with changes not on disk, an empty entry being a scene never saved. All three come with scan.

addonIsStale of the editor is judged by the editor addons' code, not their version. So an editor whose code an upgrade left alone is not stale, and addonNote says so. A stale editor is refused every call but a quit, with staleNote. startedByAnEditor is an editor started by Godot's own restart or the project manager, without the arguments a server gives, and startedByAnEditorNote says what that costs. openedByAServer says a gdharness server started it, and hidden that it has no window.

port is the editor bridge's port, with portWanted and portNote when it is not the one configured. bridgeHandover is this server waiting a few seconds to take the port from the server it replaces. bridgeAvailable says the bridge is listening, and startupError why it is not, with retryingBridge while it tries again.

## editor_rescan

Makes the editor scan for files written outside it. Call it again when another tool names a class_name under unseenByEditor. editor_launch restart does it too. Needs the editor connected. A scan rewrites the class list in .godot, writes missing .uid files, and reloads scripts naming a class it brings in.

Writes under `.godot` and adds `.uid` files. Changes no script or scene.

The call needs `projectPath`.

Arguments:

- `timeoutMs` (integer): Default 30000.
- `reloadScript` (string or array of strings): Script or list to recompile after the scan, in order. A @tool script or one that does not compile is not reloaded. One with unsaved edits in a script tab is reloaded from the file, and saving the tab writes them back over it.
- `listMembers` (boolean): With reloadScript: answer full member lists. Default false.

### editor_rescan answer

waitedMs is the whole call. waitedForEditorScanMs is the part spent waiting out a scan or an import already running, given only then. waitedForEditorAnswerMs is given when an idle editor took a second or more to say so, and is how long that took. Such an editor is busy on the thread that answers with an earlier request rather than scanning. So the time is added to timeoutMs rather than taken from it, and the note says so.

stillWorking is true when a scan was still running at the end of the wait. The scan the call started is looked at once even when the wait has run out. So stillWorking is never said of a scan nothing looked at. A hidden editor imports on the thread that answers. So a large addon install can leave the rescan itself unanswered, and when the wait runs out first the answer is stillWorking.

reloadScript: reloadProblem says why a script was not reloaded. A list is answered under reloads, one entry per script with its own ok and reloadProblem.

uidsReread names each file whose .uid names a UID the editor does not hold for it. Such a file is read again before scanning, since the editor's walk passes over a file whose .uid alone changed. uidsDuplicatedOnDisk names files on disk naming one UID between them, which reading again cannot settle. project_import refresh_classes does not touch what the editor holds. A script or shader written outside the editor has no .uid sidecar until something imports it, and the scan writes one beside it.

Every script naming a brought-in class is reloaded, since what the editor compiled from it without the class stays compiled that way otherwise. One that would not reload is named under dependentsNotReloaded, and the call is not ok. Nor is it ok when the script named in reloadScript was not reloaded. A script can fail to compile against scripts the editor holds behind their files. Those are reloaded first, named under reloadedFirst, and the script is tried again.

The classes the editor could not see before a scan are noted in the project. The next editor_rescan of the same editor, from any server, names them under broughtIn and reloads what names them.

If the scan drops classes from the class cache, cacheLost names them and cacheRestored names what was rebuilt. The note says to restart an editor that lost classes before scanning again. A class the editor still holds for a script that was renamed or deleted is left out of the rebuilt cache. cacheDropped names it, and every scan until the editor restarts ends in that rebuild.

## editor_capture

Pictures a scene in the editor's 2D or 3D view, with what @tool scripts draw, which runtime_capture cannot show, or a 3D scene or model from chosen angles. Needs a visible editor, or a hidden one with draws: true.

Changes nothing.

The call needs `projectPath` and `scenePath`.

Arguments:

- `scenePath` (string): Such as "scenes/main.tscn".
- `view` (one of 2d, 3d): Default 3d for a Node3D root, else 2d.
- `angles` (array of strings): 3D, instead of the view, named as the editor's views.
- `frame` (string): With angles, fit this node, a path below the root.
- `width` (integer): Height follows unless given.
- `height` (integer): Width follows unless given.
- `outputPath` (string): Also save a PNG to this new file: absolute, outside the project.
- `inline` (boolean): Return the picture. Default true, as a JPEG when smaller than the PNG and nothing is transparent. false needs outputPath or baseline.
- `baseline` (string): Saved PNG to compare with, absolute path. Missing fails.
- `tolerance` (integer): Difference per colour channel still a match. Default 0.
- `createMissing` (boolean): Save a missing baseline, outside the project, instead of failing. Default false.

### editor_capture answer

angles answers one sheet of the saved file, each cell labelled, orthographic, the whole scene or frame fitted, lit by its own lights or a neutral one. width and height then size a cell, 512 square by default. baseline answers MATCHES, DIFFERS with each changed area in pixels and the picture that marks them, or NOT COMPARED for another size. A view's picture depends on the editor's zoom and scroll, so an angles sheet compares more reliably. The picture, with its size in pixels and which view drew it. When width or height scaled the picture, it also gives the size the view drew at. A scene with unsaved changes in the editor is captured as the editor holds it and says so. Other calls to the editor wait for the capture. The view is the editor's own, at its zoom and scroll for that scene, and in 3D with its grid and gizmos.

## editor_classes

Looks up engine and project classes. Check an API before coding against it. info reads engine classes only, script_info structure reads project ones.

Changes nothing.

Every op needs `projectPath`.

Operations (`op`):

- `query` (default, takes `filter`, `category` and `instantiableOnly`): classes by filter or category.
- `info` (needs `className`, takes `includeInherited` and `member`): one class's members, or one member.
- `inheritance` (needs `className`): ancestors and descendants.
- `page` (takes `words`, `page` and `part`): the official manual.

Arguments:

- `filter` (string): Substring of the class name.
- `category` (one of node, node2d, node3d, control, resource, physics, physics2d, physics3d, audio, visual, animation, ui): One family.
- `instantiableOnly` (boolean): No abstract classes. Default false.
- `className` (string): Class.
- `includeInherited` (boolean): Also list inherited members, under inherited.
- `member` (string): With signature and declaring class. Cheaper than the whole class.
- `words` (string): Find a page by these.
- `page` (string): Read one, such as tutorials/2d/2d_movement.
- `part` (integer): Of a long one. Default 1.

### editor_classes answer

The project's classes are read from the scripts on disk, so one written a moment ago is there before any scan. query and inheritance answer them under project_classes, project_children and project_descendants, each with its path, what it extends and whether it is abstract. filtered_count, direct_children_count and all_descendants_count count the engine classes in the lists beside them. instantiableOnly leaves out an engine class that cannot be instantiated and a project class that is @abstract or built on one that cannot be, and keeps a class extending an @abstract one. info gives each property of a class that can be made its default, the value a new one holds. includeInherited gives one entry per ancestor, nearest first, with the names of what it declares, and member reads any inherited member in full, looked for on the class and every ancestor. The whole of Control is about a hundred thousand characters. page answers the manual of the project's Godot version as plain text, from docs.godotengine.org, and keeps what it read. With words it lists pages whose title, path or headings have them all. A long page comes in parts, and headings says which part holds each.

## runtime_inspect

Reads the running game: nodes, on-screen text, a property or performance. For a scene file, scene_tree.

Changes nothing.

Every op takes `pid` and `timeoutMs`.

Operations (`op`):

- `tree` (default, takes `nodePath`, `depth`, `includeProperties` and `properties`): the live tree, current_scene naming the shown scene.
- `text` (takes `nodePath`, `limit` and `includeHidden`): visible text under nodePath, in reading order, as drawn.
- `find` (takes `nodePath`, `property`, `className`, `script`, `namePattern`, `group`, `says`, `limit` and `includeHidden`): nodes matching className, script, namePattern, group or says, reading property off each.
- `rect` (needs `nodePath`): a node's rectangle or position in canvas and window pixels.
- `property` (needs `nodePath` and `property`): a property of a node, or of objects it holds.
- `metrics` (takes `metrics`, `frames` and `seconds`): frame time, memory, draw calls, or a recording of stutter.
- `accessibility` (takes `nodePath`, `properties`, `says` and `limit`): what a screen reader is told, in a windowed Windows run with engineArgs ["--accessibility", "always"] or accessibility_support at Always Active.

Arguments:

- `pid` (number): This server's game, by pid.
- `nodePath` (string): tree, find, text: start here, default /root. rect, property, accessibility: the node, "%Player" works. property also takes an engine singleton, as runtime_invoke does.
- `property` (string): Property or script constant. A colon path reads through held objects: "_game:clock:speed", "_game:run:roster:0:traits", "size:x". A call step, "get_viewport():gui_get_focus_owner()", calls an engine method marked as only reading, with literal arguments, 'get_theme_constant("separation")'. It also calls a game method taking no arguments unless declared -> void, even one that changes the game, and runtime_wait until calls it every frame. A negative index counts from the end, and a key holding a colon is quoted, 'stock:"base:water"'.
- `depth` (integer): 0 is the node alone. Default 3.
- `includeProperties` (boolean): Every stored property. Large: prefer properties.
- `properties` (array of strings): tree: properties to read off each node, colon paths allowed. accessibility: fields to keep, such as ["role", "name"].
- `className` (string): Native class (subclasses match) or class_name.
- `script` (string): Script file on the node.
- `namePattern` (string): Case-insensitive glob on the node name, such as "Enemy*", or alternatives split at |, such as "Enemy*|Boss". Write \| for a bar in a name.
- `group` (string): Group name.
- `says` (string): Words a node shows, as drawn, ignoring case. A bare word matches anywhere, * or ? globs the whole text, | splits alternatives. accessibility: filters elements by name, value or value_text.
- `limit` (integer): find: nodes, default 100. text: lines, default 500. accessibility: elements, default all.
- `includeHidden` (boolean): Count hidden and off-viewport nodes. text: default false. find: default true.
- `metrics` (array of strings): Default all.
- `frames` (integer): Record this many frames: spread and slowest.
- `seconds` (number): Or this much wall time.
- `timeoutMs` (integer): After this, answers pending with a requestId, which runtime_invoke op result collects. Default 10000, accessibility 75000, a recording 130000.

### runtime_inspect answer

tree marks a node at the last level that has children with children_not_shown, their count, instead of children. property names a step of its path that is not there, with what was there instead.

text answers lines, count, and under omitted how many lines the limit left behind. out_of_view counts the lines left out for being drawn outside the viewport or a ScrollContainer, and a note says so. A line drawn as a copy under a node saying the same words, as an outline or a glow is, reads once. copies counts those.

text reads every line as drawn. That is rich text without tags, text only as far as it is typed out, and a translation rather than its key. An upper-case label reads in capitals and a secret field as its mask. Tab titles, menu bar titles, list items, a tree's column titles and rows read a line each. So do an open menu's items and the titles of its separators.

find answers nodes and count. hidden counts the matches left out because the engine would not draw them. out_of_view counts those left out as drawn out of view. A note says so of each. A match drawn under a matching node drawing the same words names that node under copyOf. distinct counts the rest.

find with a glob that finds nothing says under note how many nodes it would find open at both ends. A bare word that names contain says how many do and what glob would have found them. A label with a line break is matched with the break in the words. A backslash followed by n counts as one.

rect answers canvas, the node's own viewport, and window, where it is drawn in the game's window, through any embedded dialog or SubViewport. A 2D node answers where it stands. A sprite, collision shape, polygon or line also answers the rectangle it covers under covers. A 3D node answers the point to aim at, the middle of what it draws. It also answers the rectangle it covers, the camera that drew it, and behind_camera when it is not in front of one.

rect of a Control answers visible and in_view. in_view is false when it is drawn wholly outside its viewport or a ScrollContainer holding it. drawn_over names what a pointer at its centre would reach instead, such as a dialog over the screen. What a ScrollContainer holds out of its sight is not in the tree until it is scrolled to.

metrics answers frame_time, the mean wall time of up to the last 120 frames (frames_timed). It includes the game, physics and the wait for the display. frame_time_max is the slowest. Both are in seconds, and null before a frame has passed. vsync says whether a frame waits for the display, and max_fps is the frame-rate cap, 0 for none.

metrics counts frames and physics steps since the start under process_frames and physics_frames. physics_steps_per_second falls below physics_ticks_per_second when a frame needs more than max_physics_steps_per_frame or the editor's Game view slows it. fps, process_time_max and physics_time are the engine's monitors over the last second. memory_static is the engine's CPU-side allocation in bytes. render_video_mem_used, render_texture_mem_used and render_buffer_mem_used are the renderer's GPU memory in bytes.

metrics with frames or seconds records that stretch and answers then: frames, seconds, frame_time_median, frame_time_p99 (one frame in a hundred is slower), frame_time_worst, memory_static at start and end, max_fps, vsync and the five slowest frames. Each has at (seconds into the recording), physics_steps and physics_time, nodes_added, nodes_removed, added (what was added most, by scene or class), objects_change and memory_change. Frames of a game frozen by runtime_invoke are left out. A recording ends after 120 seconds.

To act while it records, give a small timeoutMs, make the calls, then collect with runtime_invoke result. A call made meanwhile takes its own time on the frame it lands in.

accessibility answers windows, each element with its role, name, value, description and placeholder. role is text for static text, button, check_box, or group for a control holding others. value_text is a range's spoken words, such as "75%". bounds is in the window's pixels. actions lists what a reader is offered (click, focus, toggle, set_value, select, expand_collapse, scroll_into_view), and focused marks the focused one.

accessibility names under node the node that made each element. A part a node made of itself has part_of, the node drawn around it that holds its words, or part_of_candidates where several are. part: announcement marks the text a window announces through. An empty name reads as nothing. Static text takes its name from accessibility_update_set_value, and _note counts the text elements on screen with none.

accessibility answers tooltip, the node's tooltip_text, which a Windows reader is not told. With nothing focused, the engine calls GdharnessRuntime focused. A read stopped at its deadline says which step it had reached.

accessibility with nodePath keeps only the elements that node and those below it made, whether as node or part_of. Each window keeps the outermost of them with what they hold, and matched counts them. A screen whose dialog sits under a long list reads with omitted greater than zero. Then raise limit or point nodePath at the dialog. The answer is not yet what is on screen.

## runtime_invoke

Sets a property, calls a method, runs GDScript or a command the game offers in the running game, or freezes and steps it. A call past timeoutMs is not cancelled: it answers pending with a requestId.

Can overwrite, remove or end what is there, through every op but `freeze`, `resume`, `commands` and `result`.

Every op takes `pid`.

Operations (`op`):

- `set` (needs `nodePath`, `property` and `value`, takes `timeoutMs`): set a property.
- `call` (needs `nodePath` and `method`, takes `args`, `properties` and `timeoutMs`): call a method.
- `freeze`: pause the tree.
- `step` (needs `frames`, or `seconds`, takes `frameKind`): run while frozen.
- `resume`: unfreeze.
- `run` (needs `code`, takes `properties` and `timeoutMs`): run GDScript.
- `commands`: list the commands the game offers.
- `command` (needs `command`, takes `args` and `timeoutMs`): run one of them.
- `result` (needs `requestId`): collect any pending runtime_* reply.

Arguments:

- `pid` (number): This server's game, by pid.
- `nodePath` (string): Such as "/root/Main/Player", "%Player", or a singleton such as Engine or PhysicsServer2D. call: also a class_name or res:// path, for a static function.
- `property` (string): A colon path goes through held objects, "_game:run:day", "_game:run:roster:0:name" or "position:x". Steps as in runtime_inspect property.
- `value` (any): Fitted to the property's type: vectors {"x": 140, "y": 300}, a colour "#ff8000", an enum name or number. An object property takes a path to one the game holds, or the text null to empty it, and a resource its res:// path.
- `method` (string): Name, or colon path through held objects, "_game:run:advance". Change a list or map with set. A 2D physics query is "get_world_2d():direct_space_state:intersect_point".
- `command` (string): From commands.
- `args` (array): Fitted to parameter types. An object takes a held one's path, "/root/Main/Hud", or a resource's res:// path. Another engine object is {"_type": its class, and its properties}.
- `code` (string): GDScript statements, run as a function body. return gives the result. await works.
- `properties` (boolean or array of strings): Read the returned object under result_properties: true for all its script variables, or a list of colon paths.
- `timeoutMs` (integer): Default 10000.
- `requestId` (integer): From a pending answer.
- `frames` (integer): Frames of frameKind.
- `seconds` (number): Or game time.
- `frameKind` (one of physics, process): Default physics.

### runtime_invoke answer

freeze pauses the SceneTree, and the game still answers every runtime_* call. Nodes that process while paused keep running, and so does a timer made with process_always, which create_timer does by default. set Engine time_scale changes the speed, frozen or not.

step answers the physics_frames and process_frames that ran, then the game is frozen again. A step of physics frames ends after one more process frame, so what moved is drawn. runtime_input sent while frozen answers input_held, and the next step or resume sends it and carries its result under input.

A game offers a command from its own script with var gdh: Node = get_node_or_null(^"/root/GdharnessRuntime") and if gdh: gdh.call(&"add_command", "save_state", "Saves the run", save_state). Without the addon the call is skipped. commands lists each with its description and the arguments of the method given. command runs one and answers its result. It fails, with what was reported, when the command's script raises a script error or calls push_error.

Errors raised meanwhile come back under errors and warnings. When ended_by_error_at is given, result is not a value the method returned. At most 20 errors and warnings are given, with errors_not_shown and warnings_not_shown counting the rest.

A game this server started that its debugger holds is said so, with where, before a call. heldAt, the object editor_output gives, says when a call reached a breakpoint.

call names under result_named the result of a method declared to return an enum, such as PROCESS_MODE_INHERIT. An Error is named as the engine words it, such as Unavailable for 2. A path that reaches no object, or an object of another class than the parameter declares, is refused. So are too few or too many arguments.

run takes code as a function body, such as var p := scene.get_node('Player') then return p.position. scene is the current scene, and get_tree() and /root paths work. The node running it is freed once it answers. Errors name the line of code. timeoutMs ends its loops, drops an await still waiting, and answers timedOut. A single engine call that blocks cannot be ended, and answers pending.

call checks a parameter typed as a script class without class_name as the class it extends. An object of another script passes the check and the engine refuses the call. The answer then says the method did not run, with the engine's reason.

set refuses a write a setter kept from changing anything, with what it reported. A write of the value the property already holds, at its own precision, answers unchanged: true. A number past the range a property is exported with, or one none of its enum values has, is written. The answer says so under outside_declared.

## runtime_capture

Pictures the running game: the screen (window with dialogs and popups), a region or node at full resolution, or a viewport. Needs a game with a window. Waits for the first frame.

Changes nothing.

Every op takes `pid`, `outputPath` and `inline`.

Operations (`op`):

- `screenshot` (default, takes `width`, `height`, `region`, `nodePath`, `zoom`, `baseline`, `tolerance` and `createMissing`): the screen.
- `viewport` (takes `viewportPath`, `width`, `height`, `zoom`, `baseline`, `tolerance` and `createMissing`): one viewport's texture.
- `clip` (needs `seconds`, takes `width`, `region`, `nodePath`, `fps` and `onNextCall`): sheets of timed frames of movement.
- `collect` (needs `clip`): sheets of a clip started with onNextCall.

Arguments:

- `pid` (number): This server's game, by pid.
- `viewportPath` (string): Default the root viewport. A hidden or minimised Window is refused.
- `width` (integer): Scale to this width (a clip's sheets too). Height follows unless given.
- `height` (integer): Width follows unless given.
- `region` (object): x, y, width, height in window pixels, as runtime_inspect rect answers.
- `nodePath` (string): Only where this node is drawn. Not with region.
- `zoom` (integer): Enlargement. Not with width or height. Default 1.
- `outputPath` (string): Also save a PNG to this new file: absolute, outside the project.
- `inline` (boolean): Return the picture. Default true, as a JPEG when smaller than the PNG and nothing is transparent. false needs outputPath or baseline.
- `baseline` (string): Saved PNG to compare with, absolute path. Missing fails.
- `tolerance` (integer): Difference per colour channel still a match. Default 0.
- `createMissing` (boolean): Save a missing baseline, outside the project, instead of failing. Default false.
- `seconds` (number): Game time to record.
- `fps` (integer): Default 8.
- `onNextCall` (boolean): Answer a clip number at once and record from the next runtime_input or runtime_invoke set, call or run. Default false.
- `clip` (integer): The number onNextCall answered.

### runtime_capture answer

A region partly outside the window is cut to it and answered clipped. The answer names the region captured in window pixels. drawnAt is given when the project draws at its own size and stretches it to the window, so the picture has the game's pixels.

nodePath captures what runtime_inspect rect answers for the node: a Control's rectangle, what a 3D node's geometry covers, or what a Sprite2D draws. zoom makes each pixel a square of pixels rather than blending it. An inline picture may be a JPEG, and the text says so. outputPath saves a lossless PNG, and the answer says where.

baseline answers MATCHES, DIFFERS with each changed area in picture pixels and the picture that marks them, or NOT COMPARED for another size.

clip shows movement: sheets of up to 16 frames, 4 across, each frame under its time in seconds of the game's own time. To see what a press or a call sets off, start the clip with onNextCall, send the call, then collect. The answer lists the calls sent while it recorded and says why a frame is plain or missing. nodePath keeps the node in the middle with a little around it. outputPath x.png saves x-1.png, x-2.png and on.

## runtime_input

Sends input to the running game, headless too. A control hidden in a ScrollContainer is scrolled to first. After a lone wheel press, every click lands on the control that took it.

Acts on the running game. Writes no file but a recording.

Every op takes `pid`.

Operations (`op`):

- `click` (takes `nodePath`, `says`, `index`, `x`, `y`, `button` and `doubleClick`): a Control named by nodePath or says, or a 3D node where drawn.
- `choose` (needs `nodePath`, takes `text` and `index`): take an item out of a menu, by its words in text or its place in index.
- `action` (needs `action`, takes `pressed`, `holdFrames` and `strength`): press or hold.
- `key` (needs `keycode`, takes `pressed`, `holdFrames`, `shift`, `ctrl` and `alt`): press or hold, not for an open menu.
- `text` (needs `text`, takes `replace`): type into the edited field.
- `mouse_click` (needs `x` and `y`, takes `nodePath`, `pressed`, `holdFrames`, `button` and `doubleClick`).
- `mouse_motion` (needs `x` and `y`, takes `nodePath`, `relativeX` and `relativeY`).
- `mouse_drag` (needs `x`, `y`, `toX`, `toY` and `frames`, takes `nodePath`, `via` and `button`): press at x, y, move each frame, release at toX, toY.
- `touch` (needs `x` and `y`, takes `nodePath`, `pressed`, `holdFrames` and `index`): finger tap or hold.
- `touch_drag` (needs `x`, `y`, `toX`, `toY` and `frames`, takes `nodePath`, `index` and `via`): one-finger drag.
- `joypad_button` (needs `button`, takes `pressed`, `holdFrames` and `device`): press or hold.
- `joypad_motion` (needs `axis` and `value`, takes `holdFrames` and `device`): move a stick or trigger.
- `record` (needs `file`, takes `seed`): save all input to file.
- `save_recording`: end it.
- `replay` (needs `file`): send a recording again.
- `sequence` (needs `steps`, or `file`, takes `watch`): run timed steps and expectations, pass or fail.

Arguments:

- `pid` (number): This server's game, by pid.
- `nodePath` (string): click: Control or 3D node, or with says where to look. choose: the PopupMenu, OptionButton or MenuButton. Pointer ops: the node whose space x and y are in, default the window.
- `says` (string): Words on the control, matched as runtime_inspect says. Best match wins, index picks among equals.
- `action` (string): InputMap action. A button whose Shortcut holds it is pressed too. ui_cancel does not close an AcceptDialog.
- `pressed` (boolean): Omit for a whole press. true holds, false releases.
- `holdFrames` (integer): Process frames to hold a whole press. Not with pressed.
- `strength` (number): Default 1.
- `keycode` (string or number): Name such as "Space" or "A", or Godot keycode.
- `text` (string): text: what to type, a newline is Enter. choose: the item's words as drawn.
- `replace` (boolean): true overwrites the field, with text "" empties it. Default false types at the caret.
- `index` (number): click: which equal match, from 0. choose: item place. touch: finger. Default 0.
- `shift` (boolean): With Shift.
- `ctrl` (boolean): With Ctrl.
- `alt` (boolean): With Alt.
- `file` (string): The recording: absolute, res:// or user://. A saved play test: absolute or res://.
- `steps` (array of objects): Each one of {"input": op, its arguments}, {"frames": physics frames}, {"seconds": game time}, {"expect": {nodePath, property, value, compare} or {says}, "timeoutMs"}, {"capture": "x.png"}.
- `watch` (array of objects): {nodePath, property} to report when a step changes it.
- `seed` (integer): Seeds Godot's global generator.
- `x` (number): Window pixels, or nodePath's space. click: point in the control instead of its centre.
- `y` (number): As x.
- `toX` (number): Release point, in x's space.
- `toY` (number): As toX.
- `via` (array of arrays): [x, y] points passed through. Default straight.
- `frames` (integer): Process frames. A hand takes 20 to 60.
- `button` (string or number): Mouse: left, right, middle, wheel_up, wheel_down or a button number, default left. Joypad: a, start, dpad_up, left_shoulder, or a JoyButton number.
- `axis` (string or number): left_x, trigger_right, or a JoyAxis number.
- `value` (number): Down and right positive, a trigger 0 to 1. Holds until another motion, or for holdFrames. 0 releases.
- `device` (number): Controller from 0.
- `doubleClick` (boolean): Second press is marked double_click.
- `relativeX` (number): Default the distance from the last injected pointer event.
- `relativeY` (number): As relativeX.

### runtime_input answer

On the hidden desktop the run's first pointer_note says why that matters. A native window no real pointer has entered gets no hover from Godot, so the runtime supplies it and the answers say hover_supplied.

click answers what was under the pointer, and what became of the control: in_tree, removed or freed. A button answers pressed_signal, whether its pressed signal fired during the click. A control is scrolled into view first, each container out from it a frame after the one inside. scrolled_into_view says whether a scroll value changed.

click by says answers found, the match it pressed. found.index is the index argument that presses the same match again. found.item names the tab, list entry, tree row or menu bar title pressed, with its kind, its says, and its index in its own control. For a row it gives the column of the cell saying the words.

found.pressedOn is "the words" for words in a RichTextLabel pressed where they are drawn. It is "the middle of the label", with a note, when they could not be placed. found.picked says why a match was picked. found.partOf names a match saying the words only as part of more.

A partOf match is refused when another control says exactly the words. It is refused too when hidden, off the screen or covered. So is one on screen taking clicks without being a button, or letting the pointer through to what is under it. Words found only inside longer words ("away" in "Faraway") rank after every other match and are refused unless index is given. Words starting a longer word count.

An empty field says its placeholder, and a control with no text of its own says its accessibility name. A disabled tab, list entry or row is refused. On a rich label link_pressed says whether the press reached a link, with link_meta giving the meta the label reports clicked, an empty one included.

A button in toggle mode, a CheckBox or CheckButton included, answers pressed with before and after, its button_pressed either side of the click. The same value twice is a click the game undid, and after is null when the click freed it. A refusal for a pointer turned off names where mouse_behavior_recursive was set.

On a 3D node landed says the interface did not swallow the press. No control under the pointer stopped it, a control letting the pointer pass included. Every viewport on the way out from the room had the pointer over what shows the room. A disabled button, a control that does not process and one mouse_behavior_recursive turned off are refused, since the press would do nothing.

choose answers what was chosen, read before the press, which is heard rather than assumed. A menu is opened rather than clicked, because its items are drawn rather than built. The item is looked for as the menu stands once open, since a game can fill a menu as it opens.

choose also answers what became of the control named: in_tree, removed or freed, since a game can rebuild its screen on the pick. It answers what the button in front of the menu shows now, when it is still there. A disabled or hidden button in front of the menu is refused, and so is a press the menu did not take.

action, key, mouse_click and joypad_button answer the event as it was sent. whole says whether the press was let go of again. pressed says whether it is left held down (true only after pressed true). A key gives the keycode, physical_keycode and unicode it carried. A controller button gives its number, its name and the device.

A held press answers held_frames. Under held_for it answers the seconds the hold lasted and the physics_frames that ran in it. A process frame is no set time, and a headless game runs them far faster than the sixty physics ticks a second that _physics_process sees.

mouse_motion answers the position and the relative movement sent, and mouse_drag from, to, motions sent and relative_total. touch answers the finger's index, the position, whole and pressed as a mouse_click has them, and emulates_mouse. touch_drag answers what mouse_drag answers, with index and emulates_mouse. joypad_motion answers the axis by number and name, the value and the device.

In the game's window the engine makes mouse events from the first finger down where emulate_mouse_from_touch is on. They carry DEVICE_ID_EMULATION.

key, mouse_click, click, joypad_button and joypad_motion answer actions, the InputMap actions the event also presses. For a motion, those are the ones its direction reaches past their deadzone, and none for one inside it. mouse_click, mouse_motion and mouse_drag answer hovered, the control under the pointer once the events are handled, or null over none. The other events are aimed at nothing.

mouse_click with a press, and mouse_drag, answer press_went_to, read before the press. It is the path of what the press went to, a control or a window embedded over the point. It is null when nothing there takes the pointer.

Given nodePath naming a Control, landed says whether what the press went to is the control or inside it. A click that did not land on a control whose mouse_filter is ignore, as a Label's is, says so under why_not_landed. One on a control with something drawn over it names that, and a window stacked above the one the control is in counts.

An action, a key, a joypad_button or a joypad_motion answers focused, the path of the Control holding the keyboard focus when it went in. A focused Control gets the event before the game's _unhandled_input, so Space or Enter on a focused button presses the button. Where the press moved the focus, focused_after names the Control holding it once the event was handled, or null when nothing does. A click and a mouse_click answer focused_after too, read in the viewport holding what was clicked.

A key that a focused LineEdit or TextEdit took as typing names that field under typed_into, and what it holds under holds. A field being edited keeps the key from the game's _unhandled_input. editing_ended true, on a key or on text, is a LineEdit that stopped being edited, as Enter does by submitting it. It keeps the focus, and nothing typed into it lands until it is clicked again. text with the focus on a control that is no LineEdit or TextEdit answers holds null and a note saying so.

A mouse_click, mouse_motion or mouse_drag given nodePath answers it under path. Its points are in the pixels of the window they went to, and window names that window when it is not the game's own. One with a point outside the viewport it went to says so under outside_viewport, with the viewport's rectangle, and no control there receives it. A wheel button is always a whole step, as a mouse sends one. A lone wheel press holds the viewport on the control that took it, so every later click lands there.

key is not for a menu a click has opened, so use choose there. An OptionButton or PopupMenu pops up as a window of its own that a key never reaches. So arrows move nothing and Enter closes it unchosen. An embedded dialog whose owner reads keys in _input gets them.

An engine dialog is not answered by action. AcceptDialog reads the Escape key itself and never asks the InputMap, so ui_cancel goes in and the question stays up. action answers shortcuts, the buttons it was sent to as their Shortcut. shortcut_pressed is the one pressed, null when none took it. At most one button takes it, the last in the tree that does, passing over one that is disabled, hidden or outside its shortcut context.

record saves all input. replay sends it on the same frames, so start from the same state. Unseeded randomness, time and threads can differ. A frozen game takes neither, and freeze waits for both to end. set, call, choose and click scrolling are not replayed. From the first frame, use editor_run env GDHARNESS_RECORD, then GDHARNESS_REPLAY, set to the file.

text answers what it landed in and what the field then holds (a secret field as its mask), a character at a time. With a dialog focused the field is that dialog's focus, where the keys go. replace false types at the caret, so a field reading 2.1 typed "0.3" at reads 2.10.3. A joypad axis stays where a motion puts it until another motion moves it, and holdFrames needs a value other than 0.

## runtime_wait

Waits on the running game. Arm a watch before the call that causes the change, since a change can be over before your next call. A call sent beside a wait can run during it, noted in ranAlongside. A game held by its debugger answers nothing until it resumes.

Changes nothing.

Every op takes `pid`.

Operations (`op`):

- `frames` (needs `frames`): frames pass.
- `seconds` (needs `seconds`): game time passes, which headless frames do not measure.
- `signal` (needs `nodePath` and `signal`, or `watch`, takes `timeoutMs`): wait for the signal and answer with what it carried, at once if the watch saw it fire.
- `watch` (needs `nodePath`, takes `signal` and `property`): record a signal or property, answering the number signal or recorded takes as watch.
- `recorded` (needs `watch`): what a property watch recorded.
- `until` (needs `nodePath`, or `says`, takes `property`, `value`, `compare`, `includeHidden` and `timeoutMs`): wait for property to read as value, or for the words in says to appear under nodePath.

Arguments:

- `pid` (number): This server's game, by pid.
- `frames` (integer): Frame count.
- `seconds` (number): Game time, scaled by Engine.time_scale.
- `nodePath` (string): Such as "/root/Main/Player" or "%Player". until with says defaults to /root.
- `signal` (string): watch takes it or property, not both.
- `watch` (integer): From an earlier watch, used up by the answer. signal takes it instead of nodePath and signal.
- `property` (string): watch: recorded every frame. until: name or colon path as runtime_inspect reads.
- `value` (any): Fitted to the property's type and compared at its precision. An enum takes a name or a number, and an object property the text null.
- `compare` (one of ==, !=, >=, <=, >, <): Default ==. Use >= or <= for a counter that steps.
- `says` (string): Words to appear instead of a property, matched as runtime_inspect says. Not with property.
- `includeHidden` (boolean): With says: count hidden and off-viewport words. Default false.
- `timeoutMs` (integer): Answer anyway after this. Default 5000.

### runtime_wait answer

until answers met, and value, the last reading of the property when the wait answered, whatever the wait asked for. A wait that was not met also answers waited_for, the value it compared against. elapsed_ms and frames say how long it waited.

until with == or != answers outside_declared when the value waited for is not one the property declares. A number no value of an enum has, or one past an export range, is waited for all the same. A game may store one.

until with says counts the frames the wait spanned and the looks it took. looking_ms and longest_hold_ms say how long the looks took. A wait that runs out while a hidden node holds the words says so under unseen_note. What is drawn over a node is not looked at, so words under a dialog or a panel count either way.

signal with a watch answers at once, with fired_before_wait, when the signal fired after the watch was armed, and otherwise waits for it. times counts how often it fired, and args is what the first carried. fired_after_ms is the milliseconds from the arming to the first, and elapsed_ms how long the wait itself took. A watch that never fired says that one fired before the arming is not counted. The watch goes with the answer either way.

recorded answers changes, each with value and frame, the process frames since the watch was armed, 0 for the reading at arming. elapsed_ms is the wall-clock milliseconds since the arming. game_time is the seconds of process time the game was given since the arming, scaled by Engine.time_scale as a tween is.

Use game_time as the clock, since a headless game runs process frames far faster than 60 a second. A property that changes every frame records one change a frame up to 1000, an answer of tens of thousands of characters. frames and elapsed_ms say how long it recorded.

recorded answers calls, each runtime_invoke set or call and runtime_input sent while it recorded, in order. Each has call (the tool and op) and what it was given of path, method, property, action, keycode, button, pressed and says. Its frame is the last reading taken before it ran. So what it changed shows from the next reading at the earliest. Two calls sent one after the other arrive frames apart, which frame tells apart from a delay in the game itself.

calls_dropped counts any call past 1000. dropped says so when more than 1000 changes came. ended says recording stopped before it was collected: the node was freed, the path stopped reading, or 120000 ms passed.

## debug_breakpoint

Sets, removes and lists breakpoints. One set before editor_run holds from the first frame. The set is kept in the project until removed. The addon turns on network/debug_adapter/sync_breakpoints.

Can overwrite, remove or end what is there, through `remove`.

Every op needs `projectPath`.

Operations (`op`):

- `set` (needs `scriptPath` and `line`, takes `pid`).
- `remove` (needs `scriptPath` and `line`, takes `pid`): remove a breakpoint, whoever set it, the editor's gutter included.
- `list`: held breakpoints under held, and the connected editor's gutter under setInEditor.

Arguments:

- `scriptPath` (string): In the project, such as "scripts/player.gd".
- `line` (integer): From 1.
- `pid` (number): This server's game, by pid.

### debug_breakpoint answer

Every answer lists the whole set under held. With an editor of this project connected, the ones set in its gutter are under setInEditor. A set on a line the engine never stops on is refused. The refusal names the next line it does stop on. A set on a script behind a link that leads out of the project is not read, so its line is not checked. lineNotChecked names the link.

With an editor of this project connected a set goes through the editor's debug adapter. With none, or with an editor that has another project open, it is held here. editor_run start starts the game itself unless silent: false lets a connected editor play it.

A game this server started is handed every breakpoint held here as it starts, and one set while it runs reaches it too. The set answers once the game has taken it, which it does between frames. So a call made after the answer stops there (runningGame says so).

A game this server started carries on past a script error, and editor_output has the error with where it happened. Started with editor_run start stopOnError: true, it stops at the first one instead, a script that does not parse included. debug_state reads the stack and variables there, in the callers too, debug_control continue goes on, and heldAt names the error. An error an evaluate raises does not stop it.

The editor keeps a breakpoint set through its adapter for one play. So every breakpoint this server holds is sent again before each play editor_run starts, and the start answer lists them under breakpoints. The set is also kept in the project, for the server that comes after a reconnect. A breakpoint stays until it is removed here, whichever server set it. Setting one here never takes the ones set in the editor's gutter away.

Removing a line here clears it whoever set it. A remove takes any line. With no editor connected it answers removed false when none was held there, and says why.

breakpointsAtRisk names an editor whose network/debug_adapter/sync_breakpoints was turned off, here and in editor_status, since Godot then clears breakpoints when a debug session opens.

## debug_control

Pauses, resumes and steps the debugged game. Variables and stack: debug_state. A step answers with the stack once stopped again, or heldAgain false after ten seconds. pause and step_out need a game this server started. To stop an editor-played game, set a breakpoint.

Acts on the running game. Writes no file.

Every op takes `pid`.

Operations (`op`):

- `pause`: stop now, answer the stack.
- `continue`: resume.
- `step_over`: run the current line.
- `step_into`: run the line, stopping inside calls.
- `step_out`: finish the function.

Arguments:

- `pid` (number): This server's game, by pid.

### debug_control answer

A game the editor plays is moved through the editor's debug adapter. It answers a pause by reporting the game stopped while leaving it running, and implements no stepOut. A game this server started itself has its keeper as its debugger, which does both.

pause breaks into the game wherever it is, a script spinning in a loop included. That is how a game hung on its first frame is asked where it is. A pause answers paused false after thirty seconds, with the request still standing. A loop that runs few lines between sleeps can take seconds to stop.

A pause or step that lands between frames or in the runtime addon is stepped on to the game's next script line. Stepping on lasts up to five seconds. A stack still in the addon says so in a note. A step that stops on a line holding a breakpoint says onBreakpoint under held, whether the step ended there or ran into it.

A pause that reaches a game a breakpoint has just stopped makes the engine print an error. The run's output keeps it as info with raisedBy debug_control pause.

step_out runs to the end of the current function and stops at the next line run at its caller's depth. That is in its caller, or wherever script runs next when the call was the last thing its caller did. A function the engine called, such as _process, is stepped through to its end. It stops at the next line of script the game runs, which can be the same function on another node.

## debug_state

Reads where the debugged game is stopped. Game errors are in editor_output. evaluate runs the expression's calls, which can change the game.

Can overwrite, remove or end what is there, through `evaluate`.

Every op takes `pid`.

Operations (`op`):

- `stack` (default): the stack trace.
- `variables` (takes `frameId`): locals, members and globals at a frame.
- `evaluate` (needs `expression`, takes `frameId`): an expression at a frame, the first loading every global class.
- `output`: debug adapter console output.
- `messages`: the game's own EngineDebugger messages.

Arguments:

- `pid` (number): This server's game, by pid.
- `frameId` (number): From a stack answer. Default the innermost.
- `expression` (string): GDScript, with self's members, locals, autoloads and global classes in scope, such as wave.spawned[0] or Ledger.entries.size().

### debug_state answer

For a game this server started, this server's own debugger answers. held says which thread stopped and why, and output is what the game printed. A typed array or dictionary is typed as declared, such as Array[String]. A list or a dictionary shows its first 20 entries and says how many more it holds. An evaluate such as items.slice(20, 40) reads the rest.

messages lists what a game this server started sent with EngineDebugger.send_message under a prefix of its own, such as "inventory:changed", the newest 200. Its values are given as text. The engine lists no threads: the one a game is held on is held.thread.

For a game the editor plays, the editor's debug adapter answers. After a reconnect a game still at its breakpoint shows a thread and no frames, and the refusal says held rather than running. debug_control continue lets it go, and the next stop carries its stack. With no runtime addon, the reason an evaluate failed reaches only the editor's Debugger panel. So a null there carries a note saying it may be either.

stack names each frame's script as the project spells it under script and on this machine under path. A function that awaited is resumed with no caller below it, so its frame is the only one.

variables lists members, the script's variables and not its constants, which an evaluate reads by name. An object is given as its class and instance id only, and evaluate reads into it. The compiler's own locals, named with @ such as a for loop's @counter_pos, are left out. A frame the stack no longer holds is refused. A scope whose values did not arrive in time answers variables null and is named under valuesMissing.

evaluate is worked out by the game at the frame, with the frame's instance as self. The frame's locals, the globals and every global class are in scope. On Godot 4.7 a frame with no instance, a static function's called on its class, is refused, and the frame below it has one. Godot 4.8 evaluates there. An error the expression raises does not break the game.

evaluate of an expression that does not parse, or fails as it runs, comes to null with failed saying why. A null with no failed is the value. The error the engine prints for it is in the run's output as info with raisedBy debug_state evaluate. It does not count among the run's errors.

A global class that does not parse makes the first evaluate of a run fail, and the answer says so under note. stack, variables and evaluate are then refused until the game next stops. For a game the editor plays, the stack still reads true, and only variables and evaluate are refused.

An expression evaluated while the game is held inside a runtime_invoke call reports what it raises as raised by that call. The call's answer says so under errorsNote.

## debug_objects

Counts the running game's objects by class and compares snapshots to show what an action kept alive. Only for a game this server started, whose editor_run start answered through gdharness. Needs an engine with debug features.

Changes nothing.

Every op takes `pid`.

Operations (`op`):

- `snapshot`: count by class, most first, kept under an id.
- `diff` (needs `before`, takes `after`): changed classes between two snapshots of a run, biggest first.

Arguments:

- `pid` (number): This server's game, by pid.
- `before` (string): Earlier snapshot id, such as s1.
- `after` (string): Later id. Default a new snapshot.

### debug_objects answer

A scripted object is counted under its script's class_name, or under the script's path when it declares none, with its engine class beside it. An inner class is counted apart under its outer script's name and its own, as Gait.Limb, when gait.gd declares class_name Gait, or res://game/gait.gd::Limb when it declares none, and a nested one chains on (Gait.Limb.Deep). An object whose script has no file and that no script in the snapshot declares as an inner class is counted under its native class, and note says how many. kind says whether a class is RefCounted, a Node or neither, and refCounted and nodes total them. The editor's ObjectDB Profiler takes every snapshot a game the editor plays sends, which is why it is only for a game this server started.
