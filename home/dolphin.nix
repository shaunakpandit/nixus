# Dolphin's sidebar places. Managed here, so Dolphin can't save sidebar edits; change this list instead.
# Remote mounts (rclone, sshfs) need no entry: Solid lists them under Remote while mounted.
{ config, ... }:
let
  home = config.home.homeDirectory;
  place = title: href: icon: ''
    <bookmark href="${href}">
     <title>${title}</title>
     <info><metadata owner="http://freedesktop.org"><bookmark:icon name="${icon}"/></metadata></info>
    </bookmark>
  '';
in
{
  xdg.dataFile."user-places.xbel".text = ''
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE xbel>
    <xbel xmlns:bookmark="http://www.freedesktop.org/standards/desktop-bookmarks">
     <info>
      <metadata owner="http://www.kde.org">
       <kde_places_version>4</kde_places_version>
       <withBaloo>true</withBaloo>
      </metadata>
     </info>
    ${place "Home" "file://${home}" "user-home"}
    ${place "dev" "file://${home}/dev" "folder-development"}
    ${place "notes" "file://${home}/notes" "folder-notes"}
    ${place "Desktop" "file://${home}/Desktop" "user-desktop"}
    ${place "Documents" "file://${home}/Documents" "folder-documents"}
    ${place "Downloads" "file://${home}/Downloads" "folder-downloads"}
    ${place "Music" "file://${home}/Music" "folder-music"}
    ${place "Pictures" "file://${home}/Pictures" "folder-pictures"}
    ${place "Videos" "file://${home}/Videos" "folder-videos"}
    ${place "Network" "remote:/" "folder-network"}
    ${place "Trash" "trash:/" "user-trash"}
    ${place "Modified Today" "timeline:/today" "go-jump-today"}
    ${place "Modified Yesterday" "timeline:/yesterday" "view-calendar-day"}
    </xbel>
  '';
}
