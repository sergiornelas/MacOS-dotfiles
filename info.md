# Info configuration

## Default shell in macOS

Update 29/11/2024:
<https://mmazzarolo.com/blog/2023-11-16-my-fish-shell-setup-on-macos/>
You have to reboot to apply changes

If fish updates:
Best way: System Settings/Users & Groups/{your user} advanced options (right
click)/Login shell.

28/09/2025:
Remember that yabai wasn't working until you updated the updated fish version
default shell:

/opt/homebrew/Cellar/fish/4.1.0/bin/fish

## Mac OS Key-Repeat Tester

<https://mac-key-repeat.zaymon.dev/>
defaults write -g InitialKeyRepeat -int 14
defaults write -g KeyRepeat -int 1
defaults write -g ApplePressAndHoldEnabled -bool false

## Install Nerd Fonts

brew install --cask font-hack-nerd-font
That's all you need to show the cool emoticons on sketchybar

Iosevka font doesn't support the emoticons

## How to fix Homebrew

Error: Permission denied @ apply2files - /usr/local/lib/docker/cli-plugins
>> mkdir -p /Applications/Docker.app/Contents/Resources/cli-plugins
>> brew cleanup

## Install gSwitch for toggling between battery dynamic and gpu power mode

<https://github.com/CodySchrank/gSwitch>

## Don't forget to turn off Automatically rearrange Spaces based on most recent use when implementing Yabai

System settings / Desktop & Dock / Automatically rearrange Spaces based on
most recent use (at the bottom)

## Yabai doesn't work if you disable Displays have separate Spaces

Desktop & Dock > At the bottom
This option makes the displays (builting and external) combine into just big one
Has conflicts with Yabai (M4)

## Change/add chromium extension keymaps

chrome://extensions/shortcuts

## Chrome extension that enables changing the new tab site

New Tab Redirect
<https://chromewebstore.google.com/detail/new-tab-redirect/icpgjfneehieebagbmdbhnlpiopdcmna>

## Yabai borders

<https://github.com/FelixKratz/JankyBorders>

## Custom cursor

1. Restore the cursor:
System settings > Accessibility > Display > Scroll down to pointer and
click reset colors
2. <https://github.com/alexzielenski/Mousecape/releases>
download Mousecape_1813.zip
3. select cursor
<http://www.rw-designer.com/gallery?search=&by=>
4. tests cursor here
<https://www.w3schools.com/cssref/tryit.php?filename=trycss_cursor>
5. For adding Mousecape in the Background:
Open mousecape app -> Install helper tool -> Sweet
A pop up must show.
If that doesn't work, go to System Settings, Privacy & Security, Accessibility
Then plus sign and add Mousecape

## Keyboard-only operation of macOS apps

<https://shortcat.app/>

## Add personal git user as owner in the PR's in my repos

📁.git/config
At bottom:

```gitconfig
[user]
 name = sergiornelas
 email = sergio.ornelas.92@outlook.com
```

## Global gitignore

<https://www.squash.io/how-to-git-ignore-node-modules-folder-everywhere>

touch ~/.gitignore_global
Add: node_modules/
git config --global core.excludesfile ~/.gitignore_global

## Rich oldschool fonts

<https://int10h.org/oldschool-pc-fonts/fontlist/>

## Doom in terminal

1. >> brew install zig
2. Clone this repo: <https://github.com/cryptocode/terminal-doom>
3. Move into the repo's directory (terminal-doom)
4. Execute the building and run commmands in the repo's README:

>> zig build -Doptimize=ReleaseFast
>> zig-out/bin/terminal-doom

## Alfred karabiner mappings make it work

Alfred Preferences > General > Alfred Hotkey: cmd + esc
(left_shift + space sends left_cmd + esc)

Alfred Preferences > Appearance > Options > Focusing to "Compatibility Mode"

Query history: ctrl + p goes back, ctrl + n goes forward.
ctrl + n sends ctrl + ↓, which macOS takes by default. Disable "Application windows" (ctrl + ↓) in:
System Settings > Keyboard > Keyboard Shortcuts > Mission Control

Keep "Mission Control" (ctrl + ↑) enabled, hyper + 9 uses it.

## Alfred calculator with commas as thousands separator

55,000 + 100 = 55,100

Alfred Preferences > Features > Calculator:

- Input: enable "Ignore thousands grouping separator"
- Output: enable "Show thousands grouping separator"
- Both menus: "Use macOS locale specified decimal separator" (region is en_MX)

The copied result has no commas (55100).

## Spotlight karabiner mappings make it work

Spotlight's frontmost bundle id is com.apple.campo (Siri AI.app), not
com.apple.Spotlight.
Check it in Karabiner-EventViewer > Frontmost Application.

"Show Spotlight search" must be enabled in:
System Settings > Keyboard > Keyboard Shortcuts > Spotlight

left_shift + space now opens Alfred, so Spotlight has no karabiner shortcut to open it.
If one is added, send right_cmd + space, since skhd takes lcmd + space (qat sessions)

## Brave browser not blocking youtube ads

Check for update or all components:

brave://components/

If this is not working, clear cache

## Mousecape Tahoe OS

<https://github.com/AdamWawrzynkowskiGF/Mousecape-TahoeSupport/releases/tag/PreRelease-v01>

For those that can't see the icons applied:
System settings > Accessibility > Display > Scroll down to pointer and click
reset colors

## Add music to Iphone

yt-dlp -x --audio-format mp3 --embed-thumbnail --add-metadata -o "%(title)s.%(ext)s" <https://www.youtube.com/watch?v=piUHpVKke2E>

1. Descarga la cancion con el comando
2. En la app de Music, presiona cmd + o, selecciona la cancion descargada
2.1 _Repite el proceso con todas las canciones que quieras_
3. En finder, selecciona el Iphone, busca la seccion de Musica, y sincroniza
   todas las canciones.

## Ya te la sabes site DNS for chrome settings (no blocks reddit)

<https://family.cloudflare-dns.com/dns-query>

- Al archivo 'aquel', no cambiarle los permisos (chmod 777)
Se corrompe el archivo y hay que volver a descargarlo.
Incluso los DNS del browser configurados dejan de funcionar

- El archivo, si se encripta (vim -x), deja de funcionar (se corrompe).

- En el file, no olvides poner todas las vertientes:
<www.site.com>
0.0.0.0 site.com
0.0.0.0 <www.site.com>
site.com
NO utilices el https:// ?

- Aveces tarda en aplicar efecto, mucho como unos 10-15 minutos

## Zathura as default pdf reader

1. Right click on the pdf file
2. Get info
3. Open with: Zathura
4. Change all

Install Zathura:
<https://github.com/homebrew-zathura/homebrew-zathura>

## Git doesn't save (add) the changes correctly

Run this command:

rm .git/index.lock

## Run battlenet

Clean this file:

`/etc/hosts`
